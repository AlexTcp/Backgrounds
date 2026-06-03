# Plan

_Generated: 2026-05-13_
_Plan finalized: 2026-05-13_

## Summary

Four new relics, hitting distinct untapped mechanical levers:

1. **Tracadolç** — Rare, combo-driven placement mult (reads `ScoreManager.combo_count` for scoring; currently only Counterweight touches it). Small.
2. **Espurnejant** — Rare, introduces a new `IGNITE` WallModifier kind that re-emits placement scoring on filled neighbours. Medium.
3. **Refracció** — Legendary (first relic in the empty tier), point-symmetric mirror placements; documented exception to tile conservation. Medium-Large.
4. **Espurgador** — Rare, color-picked permanent shard removal from the bag/discard. First "thinning" relic. Small-Medium.

(One additional proposal — Refari, shop reroll button — was discussed but not approved; brainstorming halted before adding.)

## Approved Items

### 1. Tracadolç (Combo Crescendo)

- [x] **Rare relic — combo-driven placement multiplier** — Implemented as specced: `COMBO_PLACEMENT_MULT = 26` in `relic_effect.gd`, mirrored in `RelicManagerNode.cs` + `RelicIconFactory.cs`. `RelicManagerNode.get_combo_placement_mult()` sums magnitudes. `ScoreManagerNode.score_placement` folds `combo_count × bonus` into the multiplier (read before the per-placement combo increment, so first placement contributes 0×). `tracadolc.tres` (Rare, magnitude 0.5) appended to `RELIC_PATHS`. Glyph `♬` added. `dotnet build` clean.

**Summary.** Each placement adds `+0.5 × combo_count` to the placement multiplier, turning `ScoreManager.combo_count` (currently only consulted by Counterweight's decay protection) into a real scoring lever. Rewards uninterrupted streaks within a draft; pairs with line-mult and adjacency-mult builds.

**Implementation Plan.**
- Add `COMBO_PLACEMENT_MULT` to `RelicEffect.Type` in `scripts/shop/relic_effect.gd` (next free slot = 26, after `ON_BAG_RESHUFFLE_MULT = 25`). Mirror in `RelicManagerNode.cs` `EFFECT_*` constants.
- Add `RelicManagerNode.get_combo_placement_mult() -> float` returning `Σ (effect.magnitude × copies_owned)` across owned relics with this kind, modelled on `get_adjacency_mult_bonus()` / `get_line_mult_bonus()`.
- In `ScoreManagerNode.score_placement`, fold `combo_count × rm.get_combo_placement_mult()` into the placement multiplier alongside existing adjacency / wall-modifier mult bonuses. Apply **before** `combo_count` is incremented for this placement so the first placement of a draft has a 0× contribution and the bonus grows from prior combo.
- Add `resources/items/relics/tracadolc.tres` (Rare, 10g, `effect_type = 26`, `magnitude = 0.5`, name "Tracadolç", description "+0.5× mult per combo on placement"). Append path to `RelicManagerNode.RELIC_PATHS`.
- Extend `ShopPanel._make_icon` glyph fallback (single non-ASCII glyph, e.g. `♬`).
- Edge cases: Counterweight + Tracadolç compounds across drafts via persisted combo — desired synergy, no special case.
- Testing: `dotnet build Vadosa.csproj` + in-editor F5; verify placement float values escalate with combo, and Counterweight carry-over works.

**Effort estimate** — Small.

**Dependencies** — None (reuses existing relic-effect plumbing).

### 2. Espurnejant (Ignite WallModifier)

- [x] **Rare relic — new `IGNITE` WallModifier kind** — **Scope reduced.** Mid-implementation discovered that `IGNITE` infrastructure was already fully built: `WallModifier.Kind.IGNITE` enum value, `WallModifierManagerNode._trigger_ignite()` walking `HEX_NEIGHBORS`, `WallBadgeRenderer` `↯` rendering, and a Rare chosen-cell relic granting it (**Pyrelight**, `pyrelight.tres`) all already exist. Pivoted to add **Espurnejant** as the **random-placement** Uncommon counterpart (Pyrelight is chosen + one-shot; Espurnejant is random + one-shot, `effect_type = PLACE_MODIFIER_RANDOM = 3`). The retrigger uses the existing `_trigger_ignite` path which calls `score_placement` directly — combo accumulates naturally on retriggers (existing dev's choice; not changed). `dotnet build` clean.

**Summary.** Adds a new `WallModifier.Kind.IGNITE`. Placing on the marked cell re-emits placement scoring for each already-filled neighbour (one-shot, not transitive). Pairs strongly with adjacency-mult builds.

**Implementation Plan.**
- Add `IGNITE` to `WallModifier.Kind` in `scripts/shop/WallModifier.cs`; magnitude = multiplier applied to re-emitted score (default `1`). Update `WallModifier.describe()`.
- Extend `WallBadgeRenderer` to count `IGNITE` like `INFECTION`, rendering as `!N`. Mixed-kind comma-join path already handles new categories.
- In `WallModifierManagerNode.on_tile_placed(row, col, color)`, after existing branches: for each `IGNITE` modifier on `(row, col)`, walk `RoseWindow.HEX_NEIGHBORS`; for each in-bounds neighbour with a filled tile, call `ScoreManager.score_placement(nr, nc, neighbour_color, adjacency_for(nr, nc), is_retrigger: true)`.
- Add `is_retrigger` parameter (default `false`) to `ScoreManagerNode.score_placement`. When true, route through the existing breakdown / `points_awarded("placement")` path but skip the `combo_count` increment.
- Do **not** call `on_tile_placed` for neighbours in the retrigger branch (prevents infinite chains; matches `INFECTION`'s bounded-spread rule).
- Re-fetch adjacency via `AdjacencyScorer.adjacency_for(nr, nc)` for each retrigger so it reflects the current (post-placement) wall state.
- Add `resources/items/relics/espurnejant.tres` (Rare, 10g, `effect_type = PLACE_MODIFIER_CHOSEN`, `grant_modifier` = `WallModifier{kind=IGNITE, magnitude=1}`). Append to `RELIC_PATHS`.
- WallSlotPicker reuses existing chosen-cell flow; mini-wall preview picks up `!N` badge automatically.
- Edge cases: corner cell with zero filled neighbours → zero retriggers (correct). Two adjacent IGNITE cells → each fires once, no transitive loop.
- Testing: `dotnet build`; F5; place onto a marked cell with several filled neighbours, verify breakdown popup `"placement"` term includes retriggers.

**Effort estimate** — Medium.

**Dependencies** — None blocking.

### 3. Refracció (Symmetric Placement, Legendary)

- [x] **Legendary relic — point-symmetric mirror placement** — Implemented. `SYMMETRY_PLACEMENT = 27` added to `RelicEffect.Type`, mirrored in `RelicManagerNode.cs` + `RelicIconFactory.cs`. `RelicManagerNode.has_symmetry_placement()` added. Mirror logic inserted in `GameManagerNode.end_draft` right after the Aurifex slice and before the discard-siblings block: computes `(mr, mc) = (grid_size-1-row, grid_size-1-col)`, checks `mc == _wall_column(mr, wall_color)` (the documented Cobalt+Emerald-only quirk), and if the cell is empty + not self-symmetric, calls `place_tile` + `score_placement` + `on_tile_placed` + line-completion checks + Aurifex slice on mirror line bonuses. **Deviations from plan**: did not add an `is_symmetry` flag to `score_placement` (existing `_trigger_ignite` precedent lets combo accumulate naturally on retriggers — kept that consistency). No distinct mirror float anchoring in `DraftPanel` — the existing `points_awarded("placement", ...)` flow handles it identically to a normal placement. `refraccio.tres` (Legendary, magnitude 0) appended to `RELIC_PATHS`. Glyph `⟡` added. `dotnet build` clean.

**Summary.** Every wall placement also fills the point-symmetric cell `(grid_size-1-r, grid_size-1-c)` if empty and if it's the natural wall slot for the placed color. Mirrored placement scores fully but does not re-trigger symmetry. Populates the empty Legendary tier.

**Implementation Plan.**
- Add `SYMMETRY_PLACEMENT` to `RelicEffect.Type` (boolean-style; presence = active). Mirror as `EFFECT_SYMMETRY_PLACEMENT` in `RelicManagerNode.cs`.
- Add `RelicManagerNode.has_symmetry_placement() -> bool`.
- Hook in `GameManagerNode.end_draft` after the existing placement sequence per iteration. Compute `(mr, mc) = (grid_size-1-r, grid_size-1-c)`. Geometric constraint: only fires when `mc == (color_idx + mr) % grid_size`. For 6×6 grid this is true only for Cobalt + Emerald — **documented quirk, not a bug**.
- If conditions hold: `GridManager.set_cell(mr, mc, color)`, then `ScoreManager.score_placement(mr, mc, color, adjacency_for(mr, mc), is_symmetry: true)` (new flag suppresses combo increment, tags breakdown context `mirror = true`), then `WallModifierManager.on_tile_placed(mr, mc, color)`, then `score_line_completion` for any line newly completed by the mirror.
- Do **not** recursively trigger symmetry from the mirrored placement.
- Tile conservation: Refracció generates tiles (documented exception to the 120-shard rule). Update `CLAUDE.md`'s tile-conservation paragraph.
- Add `resources/items/relics/refraccio.tres` (Legendary, 15g, `effect_type = <claimed_id>`, name "Refracció"). Append to `RELIC_PATHS`. Mark unique.
- Shop icon glyph: `⟡` or `◇`.
- Extend `DraftPanel` float queueing to handle `context["mirror"] == true` with a distinct anchor color so mirror floats read differently.
- Testing: `dotnet build`; F5; place Cobalt in (0,0) → verify (5,5) Cobalt fills + scores; place Crimson → no mirror (quirk holds); confirm line bonuses fire on mirror cells.

**Effort estimate** — Medium-Large.

**Dependencies** — None blocking.

### 4. Espurgador (Purge)

- [x] **Rare relic — permanently remove 3 shards of a chosen color** — Implemented. `PURGE_COLOR = 28` added to enum, mirrored in `RelicManagerNode.cs` + `RelicIconFactory.cs`. Two new methods on `BagManagerNode`: `remove_color_from_bag(color, count)` and `remove_color_from_discard(color, count)` — both iterate from end-of-array and match via `GlassCode.BaseColor` (wilds skipped automatically since `BaseColor(7) = 7 != 1..6`; doubles of the target color eligible). Naming chose `remove_color_*` to avoid collision with the existing `remove_from_discard(Array<int>)` used by Vintner's Press. `_apply_on_purchase` branch awaits `ColorPicker_Modal` (matching `+4 Doubles (Pick Color)` precedent), then removes from bag first and discard for the remainder. Cancel/Esc returns `false` → standard refund path in `purchase()` triggers. `espurgador.tres` (Rare, magnitude 3, target_color = -1) appended to `RELIC_PATHS`. Glyph `✂` added. `dotnet build` clean.

**Summary.** On purchase, opens a color picker; 3 shards of the chosen color are permanently removed from the bag (and discard). Thins the bag toward favored colors. Hooks the bag-composition lever — currently no relic *removes* shards.

**Implementation Plan.**
- Add `PURGE_COLOR` to `RelicEffect.Type`. Mirror as `EFFECT_PURGE_COLOR` in `RelicManagerNode.cs`.
- Reuse existing `target_color = -1` "pick at purchase" semantics + `ColorPicker_Modal.request` flow (already used by `+4 Doubles (Pick Color)` precedent).
- Add `BagManagerNode.remove_from_bag(color, count) -> int` and `BagManagerNode.remove_from_discard(color, count) -> int`. Match on **base color** (wilds excluded; doubles of the color eligible). Bag first, discard for remainder. Return actual removed count.
- Tile conservation: Espurgador shrinks the bag — documented exception. Update `CLAUDE.md` tile-conservation paragraph.
- In `RelicManagerNode._apply_on_purchase`, on `EFFECT_PURGE_COLOR`: `await ColorPicker_Modal.request(...)`, then `remove_from_bag` then `remove_from_discard` for remainder. Esc/Cancel refunds.
- Add `resources/items/relics/espurgador.tres` (Rare, 10g, `magnitude = 3`, `target_color = -1`, unique).
- Shop icon glyph: `✂` or `−`.
- Edge cases: if bag+discard have fewer than `magnitude` of the color, remove what's available, no refund of difference. Wilds never removed (base-color match).
- Testing: verify Cobalt-purged bag shows visibly fewer Cobalts via temporary `GD.Print` histogram or by inspecting drafts.

**Effort estimate** — Small-Medium.

**Dependencies** — `ColorPicker_Modal` must already be wired up (verify against `+4 Doubles (Pick Color)` implementation status before starting).

