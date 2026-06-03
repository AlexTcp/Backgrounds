@tool
extends ColorRect

# Self-bootstrapping controller for shaders/marble.gdshader. On _ready it makes
# sure a ShaderMaterial, two seamless FastNoiseLite textures, and a gradient
# palette are wired up — anything the artist has already set in the inspector
# is left alone, so per-instance overrides are sticky.

const MARBLE_SHADER := preload("res://shaders/marble.gdshader")
const NOISE_TEX_SIZE := 512
# Paths produced by `scripts/tools/BakeMarbleNoise.gd`. When these .tres
# resources exist they are loaded directly, skipping the ~100-200 ms
# FastNoiseLite image generation on `_ready` (see PERFORMANCE_AUDIT.md
# Step 10). Missing files fall back to runtime generation.
const BAKED_NOISE_A_PATH := "res://resources/marble_noise_a.tres"
const BAKED_NOISE_B_PATH := "res://resources/marble_noise_b.tres"

@export_range(0.0, 2.0, 0.01) var speed: float = 0.011 : set = _set_speed
@export_range(0.0, 1.5, 0.01) var distortion_strength: float = 0.55 : set = _set_distortion
@export_range(0.1, 8.0, 0.01) var scale_uv: float = 1.5 : set = _set_scale
@export_range(0.5, 16.0, 0.1) var line_thickness: float = 6.0 : set = _set_thickness
@export var palette: Gradient : set = _set_palette

# Inspector button — click to re-roll the noise seeds and re-apply the
# current script defaults. Necessary because @tool scripts don't re-fire
# _ready on existing scene instances when the script file is just saved.
@export_tool_button("Regenerate marble", "Reload") var regenerate: Callable = _ensure_material

# Runtime-switchable color schemes for the settings menu. Each entry is the
# 4-stop vein→base color ramp at PALETTE_OFFSETS; index 0 (Teal) matches the
# default built by `_make_gradient_texture()` so the boot look is unchanged.
# `SettingsModal` flips between these via `set_palette_index()` (found through
# the "marble_background" group joined in `_ready`). These are `var`, not
# `const`: GDScript constants must be constant expressions, and the
# Color()/PackedColorArray() constructors are not.
var PALETTE_OFFSETS := PackedFloat32Array([0.0, 0.18, 0.45, 1.0])
var PALETTES := [
	# 0 — Teal: pale #c3e0e3 base with cool-grey veins
	PackedColorArray([
		Color(0.497, 0.571, 0.579), Color(0.619, 0.711, 0.721),
		Color(0.688, 0.790, 0.801), Color(0.7647, 0.8784, 0.8902),
	]),
	# 1 — Violet: light lavender base, same vein-contrast ratios
	PackedColorArray([
		Color(0.507, 0.429, 0.585), Color(0.632, 0.535, 0.729),
		Color(0.702, 0.594, 0.810), Color(0.780, 0.660, 0.900),
	]),
	# 2 — Crimson: light rose-red base
	PackedColorArray([
		Color(0.585, 0.403, 0.390), Color(0.729, 0.502, 0.486),
		Color(0.810, 0.558, 0.540), Color(0.900, 0.620, 0.600),
	]),
	# 3 — Cobalt: light blue base
	PackedColorArray([
		Color(0.403, 0.481, 0.598), Color(0.502, 0.599, 0.745),
		Color(0.558, 0.666, 0.828), Color(0.620, 0.740, 0.920),
	]),
	# 4 — Amber: warm gold base
	PackedColorArray([
		Color(0.605, 0.533, 0.358), Color(0.753, 0.664, 0.446),
		Color(0.837, 0.738, 0.495), Color(0.930, 0.820, 0.550),
	]),
	# 5 — Emerald: light green base
	PackedColorArray([
		Color(0.390, 0.559, 0.442), Color(0.486, 0.697, 0.551),
		Color(0.540, 0.774, 0.612), Color(0.600, 0.860, 0.680),
	]),
	# --- bold two-tone ramps (mirror of BackgroundManager.Palettes 6..9) ---
	# 6 — Neon (teal → magenta)
	PackedColorArray([
		Color(0.04, 0.10, 0.15), Color(0.09, 0.42, 0.49),
		Color(0.72, 0.16, 0.52), Color(1.00, 0.36, 0.80),
	]),
	# 7 — Sunset (indigo → gold)
	PackedColorArray([
		Color(0.07, 0.05, 0.17), Color(0.34, 0.17, 0.42),
		Color(0.90, 0.42, 0.22), Color(1.00, 0.82, 0.34),
	]),
	# 8 — Toxic (plum → lime)
	PackedColorArray([
		Color(0.09, 0.04, 0.13), Color(0.33, 0.10, 0.40),
		Color(0.44, 0.70, 0.14), Color(0.80, 1.00, 0.30),
	]),
	# 9 — Ember (black → fire)
	PackedColorArray([
		Color(0.05, 0.03, 0.04), Color(0.30, 0.06, 0.07),
		Color(0.85, 0.20, 0.09), Color(1.00, 0.66, 0.20),
	]),
]


func _ready() -> void:
	_ensure_material()
	# Only the group join is editor-gated — `_ensure_material()` must always run
	# or the runtime marble shows the flat fallback color with no veins.
	if not Engine.is_editor_hint():
		add_to_group("marble_background")


# Swap the marble's color ramp to PALETTES[idx]. Called from SettingsModal.
func set_palette_index(idx: int) -> void:
	idx = clampi(idx, 0, PALETTES.size() - 1)
	var g := Gradient.new()
	g.offsets = PALETTE_OFFSETS
	g.colors = PALETTES[idx]
	palette = g  # fires _set_palette → gtex.gradient = g (live re-upload)
	# Belt-and-suspenders: guarantee the shader binds the new ramp even if the
	# bound GradientTexture1D was somehow cleared.
	var mat := material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("gradient_palette", _make_gradient_texture())


func _ensure_material() -> void:
	var mat := material as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
		material = mat
	# Force the shader assignment every time so a tweaked .gdshader takes
	# effect on the next reload instead of being shadowed by a cached material.
	mat.shader = MARBLE_SHADER

	# Always rebuild the bound resources from current script defaults. The
	# `@tool` script can otherwise leave a stale GradientTexture1D /
	# NoiseTexture2D pinned to the in-editor material from a previous run.
	mat.set_shader_parameter("noise_a", _load_or_make_noise(BAKED_NOISE_A_PATH))
	mat.set_shader_parameter("noise_b", _load_or_make_noise(BAKED_NOISE_B_PATH))
	mat.set_shader_parameter("gradient_palette", _make_gradient_texture())

	_push_all_uniforms()


func _load_or_make_noise(baked_path: String) -> Texture2D:
	# Prefer the pre-baked .tres if the artist / build step has run
	# `scripts/tools/BakeMarbleNoise.gd` in the editor. Otherwise fall back
	# to live noise generation so the project remains runnable out-of-box.
	if ResourceLoader.exists(baked_path):
		var baked := ResourceLoader.load(baked_path) as Texture2D
		if baked != null:
			return baked
	return _make_noise_texture(randi())


func _make_noise_texture(seed_value: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.seed = seed_value
	# Low frequency = broad warp blobs. Must stay well below the vein band
	# frequency or the warp out-runs the bands and the surface degenerates
	# into nested topographic contour rings instead of branching veins.
	noise.frequency = 0.002
	# Extra octaves add fine wobble to the vein paths so cracks look detailed
	# rather than smooth perfect curves — high-def at no extra texture cost.
	noise.fractal_octaves = 6
	noise.fractal_lacunarity = 2.0
	noise.fractal_gain = 0.5

	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = NOISE_TEX_SIZE
	tex.height = NOISE_TEX_SIZE
	# seamless = true is the key setting — without it the slow infinite scroll
	# would expose the texture's tile boundary as a visible seam.
	tex.seamless = true
	tex.seamless_blend_skirt = 0.1
	tex.normalize = true
	tex.generate_mipmaps = false
	return tex


func _make_gradient_texture() -> GradientTexture1D:
	var g: Gradient = palette
	if g == null:
		g = Gradient.new()
		# Pale teal marble (#c3e0e3) with cool-grey veins. Stops scale each
		# RGB channel down from the base color in the same lightness ratio
		# the previous white palette used (~0.65 / 0.81 / 0.90 / 1.00), so
		# the marble retains its vein-vs-base contrast in the new hue.
		g.offsets = PackedFloat32Array([0.0, 0.18, 0.45, 1.0])
		g.colors = PackedColorArray([
			Color(0.497, 0.571, 0.579),
			Color(0.619, 0.711, 0.721),
			Color(0.688, 0.790, 0.801),
			Color(0.7647, 0.8784, 0.8902),
		])
	var gtex := GradientTexture1D.new()
	gtex.gradient = g
	gtex.width = 256
	return gtex


func _push_all_uniforms() -> void:
	var mat := material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("speed", speed)
	mat.set_shader_parameter("distortion_strength", distortion_strength)
	mat.set_shader_parameter("scale", scale_uv)
	mat.set_shader_parameter("line_thickness", line_thickness)


func _set_speed(v: float) -> void:
	speed = v
	var mat := material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("speed", v)


func _set_distortion(v: float) -> void:
	distortion_strength = v
	var mat := material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("distortion_strength", v)


func _set_scale(v: float) -> void:
	scale_uv = v
	var mat := material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("scale", v)


func _set_thickness(v: float) -> void:
	line_thickness = v
	var mat := material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("line_thickness", v)


func _set_palette(g: Gradient) -> void:
	palette = g
	var mat := material as ShaderMaterial
	if mat == null:
		return
	var gtex := mat.get_shader_parameter("gradient_palette") as GradientTexture1D
	if gtex == null:
		mat.set_shader_parameter("gradient_palette", _make_gradient_texture())
	elif g != null:
		gtex.gradient = g
