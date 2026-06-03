# Mobile shader fix — "fractured rectangles" on Android (GL Compatibility)

Reference for fixing background shaders that look correct on desktop but render as
**coarse rectangular bands / blocky plateaus** on Android. Confirmed working on **Starfield**;
this is the recipe to apply to the rest.

## Symptom

On the phone a procedural shader splits into rectangular regions with hard seams — smooth *inside*
each region, discontinuous *across* region boundaries. It looks fine on desktop.

## Root cause

Android GL Compatibility runs fragment shaders at **`mediump`** float precision (desktop uses
`highp`). The procedural noise hashes compute a large intermediate and then take its `fract`, e.g.:

```glsl
float hash21(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
```

Here `p.x * p.y` reaches ~5000, but **`mediump` is only exact to ~2048**, so `fract(p.x*p.y)` snaps to
the same value across a whole lattice cell → the noise collapses into visible blocks/bands. The hash
*inputs* are small and fine at mediump; only the internal large-float `fract` overflows.

(Texture-noise styles like **marble** look fine on mobile precisely because they never do a large-float
`fract` in the shader — they sample a baked noise texture instead.)

## What did NOT work

Adding `highp` qualifiers to the hash (`float hash21(highp vec2 p)`) — **Godot GL Compatibility on the
device ignores the qualifier**, so it had no effect. Do not rely on `highp` for the mobile fix. (The
`highp` edits already sprinkled in other shaders are harmless no-ops; remove them as you touch each file.)

## The fix: precision-independent integer/bitwise hash

Replace the float hash with one built from `floatBitsToUint` + `uint` integer math. Integer ops are
**exact in GLES3 regardless of float precision**, so neighbouring cells always get distinct values — no
overflow, no collapse. Same function signature, so callers (`vnoise`/`fbm`/etc.) are unchanged.

### Starfield (the confirmed fix)

`shaders/starfield.gdshader` — replaced the `hash21` body with:

```glsl
// Precision-independent hash: integer/bitwise math is exact in GLES3 even when
// the device ignores `highp`, so neighbouring lattice cells get distinct values
// instead of collapsing to a constant plateau (the mediump fract(p.x*p.y) overflow).
float hash21(vec2 p) {
	uvec2 u = floatBitsToUint(p);
	uint h = (u.x * 73856093u) ^ (u.y * 19349663u);
	h ^= h >> 13u; h *= 0x85ebca6bu; h ^= h >> 16u;
	return float(h & 0x00ffffffu) * (1.0 / 16777216.0); // [0,1)
}
```

Nothing else in the shader changed. `floatBitsToUint` gives distinct bits for non-integer inputs too,
so tricks like `hash21(ip + 0.3)` (in `starLayer`) still work.

## Drop-in replacements for the three hash idioms in this repo

Match the **return type + parameter type** of the existing hash and swap the body. Keep the original
function name and signature so callers don't change.

### Idiom A — `float hashName(vec2 p)` (the common one: `fract(p*vec2(123.34,345.45))…fract(p.x*p.y)`)

```glsl
float hash21(vec2 p) {
	uvec2 u = floatBitsToUint(p);
	uint h = (u.x * 73856093u) ^ (u.y * 19349663u);
	h ^= h >> 13u; h *= 0x85ebca6bu; h ^= h >> 16u;
	return float(h & 0x00ffffffu) * (1.0 / 16777216.0);
}
```

### Idiom B — `float hashName(float x)` (`fract(sin(x*127.1)*43758.5453)`)

```glsl
float hash11(float x) {
	uint h = floatBitsToUint(x);
	h ^= h >> 16u; h *= 0x7feb352du; h ^= h >> 15u; h *= 0x846ca68bu; h ^= h >> 16u;
	return float(h & 0x00ffffffu) * (1.0 / 16777216.0);
}
```

### Idiom C — `vec2 hashName(vec2 p)` (`fract(sin(...)*43758.5453)` returning a vec2)

```glsl
vec2 hash22(vec2 p) {
	uvec2 u = floatBitsToUint(p);
	uint h = (u.x * 73856093u) ^ (u.y * 19349663u);
	h ^= h >> 13u; h *= 0x85ebca6bu; h ^= h >> 16u;
	uint h2 = h * 0x27d4eb2du; h2 ^= h2 >> 15u;
	return vec2(float(h & 0x00ffffffu), float(h2 & 0x00ffffffu)) * (1.0 / 16777216.0);
}
```

> The exact noise *pattern* changes slightly (different hash), but the look (clouds/stars/veins/etc.)
> is preserved — and it stops fracturing. Tune `*_scale`/`*_density` uniforms afterward only if needed.

## Which shaders need this

Any shader doing a large-float `fract` hash. Find them with:

```bash
cd shaders
grep -lE "fract\(p\.x ?\* ?p\.y\)|fract\(sin\(|\* ?43758|123\.34|12\.9898" *.gdshader
```

In this repo that's ~47 files. Notes:
- Shaders that sample a **noise texture** (e.g. `marble`) are already fine — leave them.
- The 6 **feedback sims** (paint/reaction/slime/wave/rain/sand) have a *separate* 8-bit-buffer problem
  and are gated off on mobile; the hash swap helps but isn't the whole story for them.
- If a shader still bands after the hash swap, the culprit is precision in the **coordinate math before
  the hash** (e.g. an unbounded `TIME * speed` scroll added to the noise coordinate growing large at
  mediump). Fix by keeping noise coordinates small/bounded, or switch that shader to a tiling
  **NoiseTexture2D** sample (the marble approach) — the bulletproof fallback.

## How to verify

1. **Shader compiles (headless, here):** run the mono Godot binary with a throwaway `SceneTree` script
   that `load()`s the edited shader into a `ShaderMaterial` and calls `get_shader_uniform_list(true)` —
   this compiles the shader text and surfaces any `uint`/`floatBitsToUint` syntax error.
   ```
   GODOT=/home/alex/DoT/Godot_v4.6.2-stable_mono_linux_x86_64/Godot_v4.6.2-stable_mono_linux.x86_64
   "$GODOT" --headless --path . -s scripts/tools/<throwaway>.gd
   ```
   (Headless can't reproduce the mobile mediump path — it only catches compile errors.)
2. **On-device (the only real check):** `./run_android.sh`, select the style, confirm the rectangular
   fracturing is gone.

## Why integer math is safe here

`floatBitsToUint` + `uint` arithmetic (multiply/xor/shift) are **core GLSL ES 3.0** and are computed at
full integer width regardless of the float `mediump`/`highp` setting — there's no large-float `fract` to
overflow. The only mediump rounding left is the final `float(h & 0xffffff) * (1/16777216)`, which just
limits the hash to ~enough distinct values for smooth noise; it never collapses adjacent cells.
