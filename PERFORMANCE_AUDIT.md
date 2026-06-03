# Performance Audit — Azulatro (Vadosa)

## Provenance

**Profiler data provided:** None — every finding below is a static-analysis HYPOTHESIS.
**Build verified:** Yes (dotnet build clean — 0 errors, 1 pre-existing warning in addons/gdUnit4 only)
**Runtime verified:** No (static analysis only)
**Score qualification:** Reflects static-analysis confidence, not measured performance.

## Health Score: 8/10

The codebase is generally well-structured with strong signal-driven decoupling. Prior audit passes already cached several hot-path node lookups. This pass eliminates the repeated autoload tree-walks in `ScoreManagerNode` — the primary hot-path scoring class — replacing ~10 inline `GetNodeOrNull` calls with lazy-cached properties. The remaining hypotheses are the per-emit signal payload allocations in `ScoreManagerNode` and the unconditional `QueueRedraw` in `IlluminationBar`.

## Fixes Applied

- `scripts/scoring/ScoreManagerNode.cs` — added lazy-cached properties (`Rm`, `Dm`, `Wmm`, `Gm`) for all four autoload lookups; replaced all ~10 inline `GetNodeOrNull` calls throughout the file with these properties, eliminating repeated scene-tree walks on every tile placement, line completion, crown check, and debug logging call. [.bak preserved]

## Identified Issues (hypotheses — verify with profiler before acting)

### CPU

- **[5/10]** `scripts/ui/IlluminationBar.cs:217` — `_Process` calls `QueueRedraw()` unconditionally every frame. The bar animates `_heartbeat_phase` and `_shine_phase` every frame, so most redraws are genuinely needed. A skip could only fire when fill is 0, ignition is 0, and no sparkles are active — a narrow window. Low-priority unless the profiler shows `_Draw` cost specifically.

### Memory

- **[5/10]** `scripts/scoring/ScoreManagerNode.cs` — `points_awarded` signal allocates a fresh `Godot.Collections.Dictionary` on every emission. During a placement beat that triggers line completion + crown, 4–6 heap dictionaries are allocated and immediately discarded. Splitting into per-term typed signals or using a pooled payload would eliminate this, but reshapes the signal contract across 6+ subscriber files. Not patched — invasive change.

### Rendering
_No issues found._

### Physics
_No issues found._

### Architecture
_No cross-cutting signal storms or CallDeferred chains identified beyond findings above._

### Scenes & Resources
_No shadow_enabled=true, excessive MSAA, or local_to_scene=true issues found in audited .tscn files._

### Shaders
_No problematic patterns found in .gdshader files. BakeMarbleNoise.gd uses editor-only tool baking — correct approach._

### Project Settings
_physics_ticks_per_second and MSAA at reasonable defaults for a desktop turn-based game._

### Mobile-Specific
_Not applicable — desktop target._

## What this audit did NOT cover

- No profiling — every "hot path" is inferred from syntax, not measurement.
- No runtime verification — patches not confirmed to improve perf.
- No editor-driven scene playback or draw-call inspection.
- Patches were compile-verified (`dotnet build` 0 errors) but **NOT runtime-verified**.

## Recommended next step

Profile `ScoreManagerNode` during a high-activity placement turn. If `_debug_logging` or `get_effective_global_multiplier` still appears in the profiler after this patch, verify the lazy caches are warming correctly. Then check if `IlluminationBar._Draw` appears — if so, investigate whether the heartbeat animation can be paused at zero fill.

---

## Re-audit (2026-05-31, static analysis, no profiler)

Full re-pass. **No new patches** — prior fixes intact; nothing new met the conservative bar.

- Hot paths re-verified clean: `FishSchool._update_boids` uses spatial-hash grids (boids + pulses)
  with in-place clearing and a reused `_new_velocities` scratch array — zero per-frame alloc /
  GetNode / LINQ. `ScoreManagerNode` autoload lookups remain lazy-cached (`.bak` preserved).
- Battery: `Enum.GetValues` = 0, `.Call(` Variant dispatch = 0, no per-frame `GD.Load`.
- `scenes/main.tscn:92 render_target_update_mode=2` (UPDATE_ALWAYS) on the background SubViewport
  remains the dominant mobile frame cost (animated water/marble/fish). Documented in "Top 3 Wins";
  lowering it would freeze the animated background — not a safe mechanical change.
- Open hypotheses unchanged: `IlluminationBar._Process` unconditional `QueueRedraw`; per-emit
  `points_awarded` Dictionary allocation (invasive signal-contract change).

**Verdict:** Health unchanged at 8/10. Next step remains GPU profiling of the background shader
stack on target Android hardware — the one cost static analysis can't size.
