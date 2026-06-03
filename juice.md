# Juice pass plan

Plan for adding game-feel ("juice") to Vadosa. Captured from an interview; drives the phased work below.

## Locked decisions

- **Feel:** Balatro-loud. Quiet baseline is *not* the goal — big reactions on big events.
- **Hex aesthetic:** emerald-cut hexagon gems. Replaces the current flat-fill + border "stained glass" look across every surface (Wall, Pattern Lines, Factories, Shop strip, ghost rows).
- **Moments to juice first:** draft pick & placement, line-complete → wall landing, scoring & combos.
- **Techniques:** tweens + particles, custom shaders, screen effects + floating popups.
- **Scope:** medium pass. Full moment coverage for the three targets; new assets limited to shaders + particle-emitter tunings.
- **Audio:** skipped this pass. No SFX hooks added.
- **Explicitly out:** shop / boss-reveal / victory juice, slow-mo crescendo on line complete, persistent combo-meter HUD pill. Add later if the feel calls for it.

## Vocabulary reminder

From `CLAUDE.md`: **round** = outer Balatro stage, **draft** = inner draft-place-score cycle, **shard** = unplaced tile, **tile** = placed on the Wall, **points** (never "chips"), **relic** (only shop item class).

## Phase 1 — Emerald-cut gem look

Visual foundation. Every `HexagonTile` should pick up a faceted, emerald-cut gem appearance.

**Attempt 1 — `ShaderMaterial` + pointy-top SDF:** rendered nothing on the user's setup (suspected GL Compatibility / Android shader issue). Reverted; shader file + uid deleted.

**Attempt 2 — layered polygon `_draw` (current):** three nested hex polygons in `_draw`, scales 1.0 / 0.62 / 0.30 from center. Outer band darkened ~32%, mid band darkened ~12%, inner band lightened ~12%. Polylines at each ring transition (lightened ~35% / ~55%) form the emerald-cut step ridges. A brighter polyline across the upper three edges of the inner hex provides the top-light highlight. Low-alpha fills (α < 0.5: ghost wall cells, faded unviable shards) bypass the facet stack and render as a single flat polygon so transparency doesn't composite into a blob. Pure CPU draw, no shader — zero GL risk.

**If attempt 2 also looks wrong, fallbacks in risk order:**
1. Pre-rendered texture per color — bake the emerald-cut hex into ~256×256 PNGs per `GlassColor.Type`; `HexagonTile` becomes a `TextureRect` behind the existing polygon outline. Highest fidelity, zero shader risk, costs ~6 assets.
2. Retry the shader with a minimal canvas_item program that only samples a generated gradient, avoiding any SDF math.

**Consumers (unchanged across attempts):** `draft_panel.gd` (table shards, pattern lines, wall cells, ghost cells), `shop_panel.gd` (relic strip).

## Phase 2 — Line complete → wall flick-and-snap (~0.3s)

The biggest feel win. Today `GameManager.end_draft()` mutates wall state and updates the UI in one tick.

**Status:** landed.

- **`scripts/core/game_manager.gd`** — added `line_resolved(source_row, wall_row, wall_col, color, discarded_count)` emitted inside the `process_completed_lines` loop **before** `grid_manager.place_tile` so the UI can mask the landing cell while the flyer is in the air. Added `register_line_animation()` / `notify_line_animation_done()` for the UI to ack. `end_draft` now `await`s `all_line_animations_done` before running the terminal state transition (`SHOP` / `VICTORY` / `GAME_OVER` / `DRAFT`) so nothing snaps in mid-flight. A 1.5s safety timer force-releases the await if no UI acks (headless run or broken wiring).
- **`scripts/ui/effects/tile_flyer.gd`** — one-shot `Control` hosting a `HexagonTile`. Tweens `global_position` from source to target over 0.25s (ease-out cubic), with a parallel scale-punch (1.0 → 1.15) and landing settle (1.15 → 1.0 over 0.08s). Emits `flight_finished` then `queue_free`. No particles on landing yet — Phase 5 will add them.
- **`scripts/ui/draft_panel.gd`** — `_on_line_resolved` computes pattern-line → wall-cell global positions from the layout constants, adds the wall cell key to `_animating_wall_cells`, spawns the flyer as a z-100 child, registers with GameManager, and on `flight_finished` clears the mask, refreshes the wall, and acks. `_refresh_wall` now renders masked cells as ghosts even when `rose_window` has them as filled. The shatter puffs on the `count - 1` discarded siblings are deferred to Phase 5.

**Not done in this phase (intentionally):**
- Sibling shatter-puffs on discarded copies.
- Color-matched particle burst on wall landing.
- Overflow (wall-slot-taken or row-out-of-range) animations — these currently mutate silently.

## Phase 3 — Scoring & combo popups

**Status:** landed.

- **`scripts/scoring/score_manager.gd`** — added `points_awarded(amount, term, context)` signal emitted from `score_placement` (context: row/col/color/adjacency/base) and `score_line_completion` (context: length). Added a `_draft_breakdown` accumulator with `reset_draft_breakdown()` / `get_draft_breakdown()` so the UI can read per-draft term totals.
- **`scripts/core/game_manager.gd`** — calls `ScoreManager.reset_draft_breakdown()` at the start of `end_draft` and emits `draft_scoring_complete(breakdown)` after line animations finish (before the terminal state transition). UIManager consumes this.
- **`scripts/ui/effects/float_text.gd`** — `FloatText.spawn(parent, global_pos, text, color, font_size)`. Rises 55px, fades to α=0 over 0.7s, auto-frees. Black outline keeps text legible over any gem color.
- **`scripts/ui/effects/score_roller.gd`** — `ScoreRoller` RefCounted helper. `bind(label, initial)` + `set_target(value)` tweens through integer values via `Tween.tween_method` with duration scaled by delta (0.12s–0.6s). UIManager owns one and feeds it from `on_score_changed`.
- **`scripts/ui/effects/breakdown_popup.gd`** — `BreakdownPopup.spawn(parent, breakdown, anchor_global)`. A `PanelContainer` that lists Placement / Line Bonus / Vadosa rows with 0.12s-staggered count-ups, then a divider + Total row. Fades in, auto-dismisses after 2.5s or on click. If breakdown is all zeros the popup self-frees instantly.
- **`scripts/ui/draft_panel.gd`** — listens to `points_awarded`. Placement/line floats are buffered per wall cell until that cell's `TileFlyer` lands, then flushed (avoids floating text appearing over an empty cell). Placement float at cell center; line float offset 38px upward so they stack readably when both hit the same cell. `_dismiss_floating_overlays` on any state change clears local `FloatText` / `TileFlyer` children.
- **`scripts/ui/ui_manager.gd`** — replaced the snap-assign `score_label.text = ...` with a `ScoreRoller`. Listens to `draft_scoring_complete` and spawns the breakdown popup at the viewport's top-right so it survives the DRAFT → SHOP state transition (the popup is UIManager-owned, not DraftPanel-owned).

## Phase 4 — Draft pick & placement polish

**Status:** landed (minus table scatter — deferred, see below).

- **`scripts/ui/draft_panel.gd`** — added `_selection_pulse_pending` / `_just_placed_line` / `_just_placed_start_slot` / `_just_placed_count` bookkeeping plus `_apply_selection_pulse(tile)` and `_apply_slot_popin(slot, stagger_index)` helpers.
  - `_select_from_table`: sets `_selection_pulse_pending = true` when a fresh selection is made (not on toggle-off), so the ensuing `_refresh_factories` can punch-scale the highlighted hexes once (1.0 → 1.14 → 1.0 over 0.16s). Flag is cleared at the end of `_refresh_factories`, so repaints from other signals don't repulse.
  - `_make_clickable_shard`: added a `dimmed: bool` parameter. When a selection exists, viable-but-unselected groups render at α=0.6 with a thinner border to pull the eye toward the highlight — distinct from the existing α=0.25 unviable fade.
  - `_place_in_line`: captures `line.current_count` as `start_slot` before `place_shards_in_line`, then sets `_just_placed_*` so the following `_refresh_pattern_lines` can pop-in slots `[start_slot, start_slot + drafted.size())` with a 0.05s stagger (scale 0 → 1.12 → 1.0). Cleared right after.

**Deferred — table scatter on commit.** The DraftManager emits `on_tables_changed` / `on_shards_drafted` synchronously from inside `draft_from_table`, and the existing signal handlers call `_refresh_factories` which `queue_free`s the old table Control before `_place_in_line` even returns. Reparenting the doomed Control to animate it out requires intercepting before the refresh — a bigger refactor of the refresh flow. Noted for a follow-up pass.

## Phase 5 — Screen effects

**Status:** landed.

- **`scripts/ui/effects/screen_effects.gd`** — `ScreenEffects` RefCounted helper. `bind(layer, flash_rect)` stores a `CanvasLayer` (shake target) + a `ColorRect` (flash target). `shake(amplitude, duration)` tweens the layer's `offset` through 8 random samples with linear falloff, always settling back to the captured `_base_offset` so successive shakes don't drift. `flash(color, peak_alpha, duration)` ramps the rect's alpha 0 → peak (30% of duration, ease-out) → 0 (70%, ease-in).
- **`scripts/ui/ui_manager.gd`** — creates a full-viewport `ColorRect` on `_ready` (z_index 200, mouse-ignore, anchors fully stretched), binds `ScreenEffects` to the parent `UI` CanvasLayer + that rect.
  - Listens to `ScoreManager.points_awarded`:
    - `term == "line"`: shake + gold flash, both scaled by `context.length` (1..6 → 2..10px, 0.08..0.25s) and multiplied by an intra-draft combo factor (`1.0 + (combo - 1) * 0.35` on amplitude, `1.0 + (combo - 1) * 0.15` on flash peak). Combo increments per line event, resets on `draft_scoring_complete`.
  - Listens to `on_state_changed`:
    - `SHOP`: gold flash (peak 0.40, 0.55s) + shake (9px, 0.28s) — round cleared.
    - `VICTORY`: gold flash (peak 0.55, 0.9s) + shake (14px, 0.45s) — run cleared.
    - `GAME_OVER`: red flash (peak 0.45, 0.55s) + shake (10px, 0.35s).

**Notes / limits**
- CanvasLayer shake only affects the `UI` layer, not the `Main` Node2D world (Camera2D, GridManager). That's correct here since all visible gameplay lives in the CanvasLayer; if world-level shake is ever needed, shake the `Camera2D` separately.
- Flash ColorRect is a child of UIManager — it survives panel visibility swaps but not a scene reload.

## Non-goals this pass

- Shop, boss, and victory juice.
- Audio (intentional — this pass is pure visual).
- Combo-meter HUD pill.
- Slow-mo crescendo on line complete (chose flick-and-snap instead).

## Risks & watch-items

- **State-machine vs animation** — Phase 2's awaitable `end_draft` is load-bearing. Phase 3's breakdown popup assumes Phase 2 lands first, otherwise the popup shows before tiles arrive.
- **GL Compatibility shader** — biggest portability risk is the Android export. Shader must avoid derivatives, dynamic loops, and texture sampling. Validate statically; cannot launch Godot.
- **Hex geometry coupling** — `DraftPanel` hand-tuned constants (`PATTERN_ROW_PITCH = 70`, `WALL_CELL_SIZE ≈ 93.3`, `SLOT_SIZE = 68`). `TileFlyer` must read them, not re-hardcode.
- **Particle count on mobile** — cap `GPUParticles2D amount` around 32 per burst; amount drives cost more than lifetime.

## Suggested order

1. Phase 1 alone. Land it, look at it.
2. Phase 2 (animation refactor is the risky part).
3. Phase 3 stacked on Phase 2's signals.
4. Phases 4 & 5 in parallel — both are additive.
