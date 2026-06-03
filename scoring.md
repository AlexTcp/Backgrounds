# Scoring Reference

All point-gaining events in Vadosa, sourced from `scripts/scoring/score_manager.gd`, `scripts/scoring/adjacency_scorer.gd`, `scripts/grid/rose_window.gd`, and `GameManager.end_draft`.

Score accumulates across drafts within a round (`ScoreManager.current_score`). It only clears when the round target is cleared, the run ends, or a new run starts. Targets are set by `GameConfig.get_illumination_target(round) = base_illumination_target * 1.5^(round-1)`.

The scoring vocabulary is "points" and "mult" — there are no "chips" (this isn't poker).

---

## 1. Placement score (the main one)

Triggered for every tile moved from a completed pattern line onto the wall, in `GameManager.end_draft`.

**Formula** (`score_manager.gd`):

```
final = total_points × (base_multiplier + adjacency_mult_bonus + cell_mult_bonus) × global_multiplier
```

Where:

| Term | Source | Notes |
|---|---|---|
| `total_points` | `adjacency_count × base_points` | Computed in `AdjacencyScorer.calculate_detailed_score`. |
| `adjacency_count` | Hex axes | Starts at 1 (self); then walks **three hex axes** (horizontal, `\`, and `/`) in both directions and adds 1 for every consecutive filled neighbour before hitting a gap. |
| `base_points` | `GlassColor.base_point_value(color) + WallModifierManager.get_base_points_bonus(row, col)` | Base value is **10 for every color**. Each `BOOST_COLOR` relic copy attaches a `BONUS_BASE_POINTS` `WallModifier` (magnitude 5) to all 6 wall cells of that color (one per row), so the math is identical to the old `color_level × 5` term but stored per-cell and visible as a `+N` badge on the wall. |
| `base_multiplier` | Grid cell | Defaults to `1.0`. The legacy `cell.multiplier_bonus` mechanism is read here but never written to in current code — wall-level multipliers go through `cell_mult_bonus` instead. |
| `adjacency_mult_bonus` | Relics | `RelicManager.get_adjacency_mult_bonus()` — sum of every `ADD_MULT_ON_ADJACENCY` magnitude × copies owned. Placement +2 Mult contributes +2 per copy. |
| `cell_mult_bonus` | Wall modifiers | `WallModifierManager.get_score_mult_bonus(row, col)` — sum of every `SCORE_MULT` `WallModifier` magnitude attached to this slot. Stacks across modifiers and persists for the run. See `shop.md` "Wall modifiers". |
| `global_multiplier` | Run-wide | Starts at 1.0. No current mechanic modifies it; reserved for future effects. Preserved across rounds, wiped by `ScoreManager.reset()` on new run. |

### Adjacency worked example

Placing a Cobalt tile (base 10) with two already-filled neighbours horizontally to the left and one filled neighbour along the `\` axis below-right gives `adjacency_count = 1 + 2 + 1 = 4`. With no `BOOST_COLOR` relics owned, `base_points = 10` and `total_points = 40`. No Placement +2 Mult relics: final = `40 × 1 × 1 = 40` points.

---

## 2. Line-completion bonus

Checked immediately after each placement in `GameManager.end_draft`. Rows, columns, and antidiagonals are all treated as **lines** and share one formula.

```
line_bonus = length × 5.0 × (1.0 + line_mult_bonus)
```

| Term | Source | Notes |
|---|---|---|
| `length` | Geometry | 6 for every row and column on a 6×6 wall; 1..6 for antidiagonals (eleven antidiags total). |
| `line_mult_bonus` | Relics | `RelicManager.get_line_mult_bonus()` — sum of every `ADD_MULT_ON_LINE` magnitude × copies owned. Line +2 Mult contributes +2 per copy. |

"Complete" means every cell in that line is filled. Row/column thresholds compare against `GlassColor.ALL_COLORS.size()` (6) rather than `grid_size`, so they stay correct if dead cells are ever reintroduced. Antidiagonal completion honours the variable diagonal length.

`AdjacencyScorer.color_completion_bonus() = 10.0` is defined but **never called** from current code — no "collect all six of a color" bonus is awarded today.

Unlike placement scoring, line-completion bonuses do **not** multiply by `global_multiplier` — they are a flat award shaped only by Line +2 Mult relics.

---

## 3a. Color Crown bonus

Awarded inside `score_placement` immediately after the per-placement math: when a placement causes every cell on the placed color's **diagonal** to be filled (the 6 cells `(r, (color_idx + r) % grid_size)` for `r in 0..grid_size`), the player receives a one-time-per-round fanfare:

```
crown_bonus = 200 × crown_multiplier × global_multiplier
```

`crown_multiplier` defaults to `1.0` and is multiplied by each owned `CROWN_MULTIPLIER` relic's magnitude (3.0 per "Crown Tripler: Color" copy targeting that color) — so 1 copy → x3, 2 copies → x9, etc.

`ScoreManagerNode.awarded_crowns_this_round : HashSet<int>` tracks which colors have already paid out this round; the set is cleared by both `clear_score()` (round advance, game over) and `reset()` (new run) so the Crown re-arms next round. UI cue: `DraftPanel._spawn_crown_celebration` pulses every cell of the color's diagonal in the color tint and spawns a centered "[COLOR] CROWN" FloatText followed by the numeric value; `UIManager._on_points_awarded` triggers a tinted `ScreenEffects.flash` + medium shake. The bonus accumulates into `_draft_breakdown["crown"]` so it lands in `BreakdownPopup` at draft end.

---

## 3. Vadosa bonus (full-pyramid)

Awarded once at the start of `GameManager.end_draft` — **before** completed lines drain — when every pattern line is at its current capacity (`PatternLineManager.is_pyramid_full()`). Capacities are read live, so relic-shrunk pyramids (Cimal/Diadema/Pòrtic) trigger Vadosa at their reduced shape; wilds in a line count toward "full" since `PatternLine.is_complete()` only checks `current_count == capacity`.

```
vadosa_bonus = 100 × global_multiplier
```

No relic-driven multipliers apply — only `global_multiplier`. After awarding, `end_draft` waits 1.0s before processing line placements, so the celebration beat (centered "VADOSA!" FloatText, gold full-screen flash, screen shake, gold pulse on every pyramid + wall hex) lands on its own before the per-line tile flyers begin. Surfaces in `BreakdownPopup` after the Line Bonus row.

---

## 4. Permanent boosters purchased from the shop

Relics are the only shop content (see `shop.md`). They don't award points directly; they scale future placement scores.

| Relic | Effect on scoring |
|---|---|
| **Color +5** (Cobalt +5, Amber +5, etc.) | `BOOST_COLOR` attaches a `BONUS_BASE_POINTS` `WallModifier` (magnitude 5) to each of the 6 wall cells of that color on purchase. `score_placement` then reads `WallModifierManager.get_base_points_bonus(row, col)` and adds it to `base_points` per tile. Stacks across copies (same six cells accumulate). Badge shows the running `+N` total. |
| **Placement +2 Mult** | `ADD_MULT_ON_ADJACENCY` → +2 to the placement multiplier per copy, every placement. |
| **Line +2 Mult** | `ADD_MULT_ON_LINE` → +2 to the line-completion multiplier per copy, every completed line. |

`ScoreManager.clear_score()` (round advance, game over) resets `current_score` and `combo_count` only — `global_multiplier`, owned relics, and the per-cell `BONUS_BASE_POINTS` modifiers all persist across rounds. Only `start_new_run` wipes everything: `ScoreManager.reset()` clears the global multiplier, `RelicManager.clear_owned()` empties owned relics, and `WallModifierManager.clear_all()` strips every wall badge.

---

## Clearing a round

`GameManager.end_draft` compares `current_score` to the target after each draft resolves. Meet or exceed it and the round ends immediately: +`currency_per_clear` (5), wall resets (released tiles recycled to the discard), score clears, and the game transitions to `GameState.SHOP`. Continue in the shop runs `advance_round()`. Fail and `drafts_remaining` decrements; if it hits 0 without reaching the target, the run ends in `GAME_OVER`.

If a `RunManager.current_boss` is active, the target is passed through `RunManager.get_modified_target(target)` before comparison.
