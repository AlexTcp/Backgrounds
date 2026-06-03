# Shop Reference

The shop exists between rounds — when `GameManager.end_draft` detects a score clear, it now transitions to `GameState.SHOP` rather than jumping straight to `advance_round`. The Continue button on `ShopPanel` runs `advance_round()` to start the next round.

All shop offerings are **Relics**: a unified class that replaces the old Master Tool / Solder / Glass Level trio. Costs, rarities, effects, and the relic pool live in `.tres` resources under `resources/items/relics/` and are loaded explicitly by `RelicManager`.

## Shop framework

- **Offer count:** 7 relics per visit, laid out as a horizontal zig-zag hex strip (indices 0/2/4/6 up, 1/3/5 down). Drawn without replacement from the rarity-weighted pool by `RelicManager.generate_offerings()`.
- **Reroll.** A `Reroll ($N)` button (next to Buy/Lock in the BuyRow) re-draws the strip via `RelicManager.reroll_offerings()`. Cost escalates within a single shop visit: `get_reroll_cost() = REROLL_BASE_COST (3) + _reroll_count`, so successive rerolls cost 3, 4, 5, … `_reroll_count` resets to 0 on each fresh shop entry (the `generate_offerings()` path; reroll uses the internal `_roll_offerings()` which doesn't reset it). A **locked** offering is preserved across rerolls (captured before the re-roll and re-armed afterward, so it stays locked through repeated rerolls until unlocked/bought/shop-exit). The button disables when `currency < cost`.
- **Starting currency / per-clear:** `starting_currency = 10`, `currency_per_clear = 5` (unchanged from `default_game_config.tres`).
- **Slot cap:** none. Common relics can be purchased repeatedly and stack additively. Non-common relics are unique — once owned they drop out of the draw pool (no MVP content uses this yet).
- **Interaction:** clicking a hex selects it; a detail pane below shows `relic_name`, `description`, `cost`. A Buy button commits the purchase if `GameManager.currency >= cost`.

## Rarity, weights, and prices

`Relic.Rarity` keeps `{ COMMON, RARE, EPIC, LEGENDARY }` for future content. (Tier integers are unchanged from the pre-rename `{ COMMON, UNCOMMON, RARE, LEGENDARY }` — only the labels for tiers 1 and 2 shifted upward.)

| Rarity | Draw weight | Price |
|---|---:|---:|
| Common | 70 | 5 |
| Rare | 22 | 7 |
| Epic | 7 | 10 |
| Legendary | 1 | 15 |

Weights are used by `RelicManager` to bias the 7-without-replacement draw. With only commons in the MVP pool, weights are inert — every shop shows 7 of the 8 available commons.

## Relic effects

`RelicEffect.Type` enumerates the MVP effect hooks:

| Effect | Trigger | Magnitude |
|---|---|---|
| `BOOST_COLOR` | On purchase | Attaches a `BONUS_BASE_POINTS` `WallModifier` (magnitude 5) to each of the 6 wall cells of the target color (computed via `(color_idx + row) % grid_size`). `ScoreManager.score_placement` adds `WallModifierManager.get_base_points_bonus(row, col)` to base points per placement, so math matches the legacy `color_level × 5` term — but the bonus is now visible as a `+N` badge on every cobalt/amber/etc. cell, and stacks naturally if the player buys multiple copies. |
| `EXTRA_DRAFTS` | Per round | Each owned copy adds `magnitude` to `drafts_remaining` at `_start_new_round` via `RelicManager.get_extra_drafts()`. |
| `ADD_MULT_ON_ADJACENCY` | Every placement | Adds `magnitude × copies_owned` to the placement multiplier in `ScoreManager.score_placement`. |
| `ADD_MULT_ON_LINE` | Every line completion (row / column / antidiag) | Adds `magnitude × copies_owned` to the multiplier applied by `ScoreManager.score_line_completion`. |
| `PLACE_MODIFIER_RANDOM` | On purchase | Picks a random Wall slot and attaches `grant_modifier.duplicate()` via `WallModifierManager.attach`. |
| `PLACE_MODIFIER_CHOSEN` | On purchase (player choice) | Opens the `WallSlotPicker` modal; on click attaches `grant_modifier.duplicate()` to the chosen slot. Esc/Cancel refunds the price. |
| `OVERFLOW_TO_NEXT_LINE` | Every placement | Owning ≥1 copy lets the player commit a draft that doesn't fit a clicked pattern line — excess shards cascade into the rows below (line N → N+1 → N+2 …) until all shards land. Cascade rejects if any row in the chain blocks the wall-row repeat rule or runs out of rows. Wired through `DraftPanel._can_overflow_chain` (validation) and `PatternLineManager.cascade_place_shards` (placement). |

`RelicManager` exposes aggregators `get_adjacency_mult_bonus() -> float` and `get_line_mult_bonus() -> float`; `ScoreManager` reads these every score event.

## Wall modifiers

A second persistence layer sits on the Wall itself: each of the 36 hex slots may carry a stack of `WallModifier` resources, owned by the autoload `WallModifierManager`. Modifiers persist for the entire run — `_reset_wall()` does not touch them, only `start_new_run` clears them via `WallModifierManager.clear_all()`.

`WallModifier` has four kinds today (`scripts/shop/WallModifier.cs`):

| Kind | Magnitude semantics | Trigger |
|---|---|---|
| `SCORE_MULT` | `+magnitude` to the placement multiplier | Folded into `ScoreManager.score_placement` via `WallModifierManager.get_score_mult_bonus(row, col)`, additive with the existing adjacency-mult bonus. Default magnitude `1.0` reads as `x2` since the placement multiplier starts at 1. |
| `BONUS_MONEY` | `int(magnitude)` shillings awarded | Fired from `WallModifierManager.on_tile_placed` (called by `GameManager.end_draft` right after `score_placement`). Calls `GameManager.add_currency` and emits `modifier_triggered` so DraftPanel can spawn a `+$N` float. |
| `INFECTION` | Magnitude of the SCORE_MULT modifier each neighbour receives | When triggered, attaches a fresh `SCORE_MULT` to each in-bounds neighbour from `RoseWindow.HEX_NEIGHBORS`. Spread is bounded — newly attached SCORE_MULTs only fire on *future* placements, not transitively in the same draft. |
| `BONUS_BASE_POINTS` | `+int(magnitude)` to base points on every placement at this cell | Read in `ScoreManager.score_placement` via `WallModifierManager.get_base_points_bonus(row, col)`, added to the per-placement `base_points` (not the multiplier). This is the home for `BOOST_COLOR` color-relic bonuses; the badge renders as `+N`. |

**Stacking:** any number of modifiers may stack on a single cell. The combined badge in `WallBadgeRenderer` sums BONUS_BASE_POINTS into a single `+N`, sums SCORE_MULTs into a single `xN`, sums BONUS_MONEYs into a single `+$N`, and counts infections; mixed kinds render comma-separated.

**Trigger order:** modifiers fire in attach order. SCORE_MULT, BONUS_MONEY, and INFECTION are commutative across each other (different code paths), so order is currently irrelevant.

## Wall slot picker modal

`WallSlotPicker` (`scripts/ui/WallSlotPicker.cs`) is a code-only `Control` overlay parented to `UI/SubViewportContainer/UISubViewport/UIManager` (sibling of `ShopPanel`). It draws a centered panel with a mini-wall preview reusing `WallBadgeRenderer` so the player sees existing modifiers before placing. `WallSlotPicker.request(parent, relic) -> Vector2i` is an awaitable static factory; it returns the chosen `(row, col)` or `Vector2i(-1, -1)` on Esc/Cancel.

## MVP pool additions (6 wall-modifier relics, all Common, 5 shillings)

| Name | Effect | Modifier granted |
|---|---|---|
| Random x2 Score | `PLACE_MODIFIER_RANDOM` | `SCORE_MULT` magnitude 1.0 (`x2`) |
| Chosen x2 Score | `PLACE_MODIFIER_CHOSEN` | `SCORE_MULT` magnitude 1.0 (`x2`) |
| Chosen x3 Score | `PLACE_MODIFIER_CHOSEN` | `SCORE_MULT` magnitude 2.0 (`x3`) |
| Random +$2 | `PLACE_MODIFIER_RANDOM` | `BONUS_MONEY` magnitude 2 (`+$2`) |
| Chosen +$3 | `PLACE_MODIFIER_CHOSEN` | `BONUS_MONEY` magnitude 3 (`+$3`) |
| Random Infection | `PLACE_MODIFIER_RANDOM` | `INFECTION` magnitude 1.0 |

## MVP pool (8 relics, all Common, 5 shillings)

Color relics (`BOOST_COLOR`) — each attaches a `BONUS_BASE_POINTS` (magnitude 5) `WallModifier` to all 6 wall cells of the target color, visible as a `+N` badge per cell:

| Name | Target color | Per-copy effect |
|---|---|---|
| Cobalt +5 | Cobalt | +5 base points per cobalt placement (one badge per cobalt cell, stacks across copies) |
| Amber +5 | Amber | +5 base points per amber placement |
| Crimson +5 | Crimson | +5 base points per crimson placement |
| Emerald +5 | Emerald | +5 base points per emerald placement |
| Violet +5 | Violet | +5 base points per violet placement |
| Rose +5 | Rose | +5 base points per rose placement |

Pacing relics (`EXTRA_DRAFTS`):

| Name | Effect | Per-copy magnitude |
|---|---|---|
| +1 Draft per Round | `EXTRA_DRAFTS` — adds to `drafts_remaining` at the start of every round. Common, stacks across copies. | +1 draft per round |

Scoring-method relics:

| Name | Effect | Per-copy magnitude |
|---|---|---|
| Placement +2 Mult | `ADD_MULT_ON_ADJACENCY` | +2 mult on every placement |
| Line +2 Mult | `ADD_MULT_ON_LINE` | +2 mult on every completed line (row / column / antidiag share the same bonus now) |

Wild-tile relics (Uncommon, 7 shillings):

| Name | Effect | Magnitude |
|---|---|---|
| +5 Wild Shards | `GRANT_WILD_TILES` — drops N wild shards into the bag's discard on purchase. Wilds ride along with whichever color the player drafts from the same cutting table and adopt that color when the line completes. | 5 |
| First Draw Wild | `FIRST_DRAW_WILD` — for the next round only, the very first shard placed on a cutting table at the start of each draft is converted to a wild. Lifetime: armed for `current_round + 1` at purchase, expires when the round advances past the armed value. | 1 |

Bloom relics (`BLOOM_COLOR_ADJ_MULT`, Common, 5 shillings) — color-gated counterpart to Chainmaker / "Placement +2 Mult": +1 adjacency mult on every placement of the target color, stacking additively per copy:

| Name | Target color |
|---|---|
| Bloom of Cobalt | Cobalt |
| Bloom of Amber | Amber |
| Bloom of Crimson | Crimson |
| Bloom of Emerald | Emerald |
| Bloom of Violet | Violet |
| Bloom of Rose | Rose |

Crown Tripler relics (`CROWN_MULTIPLIER`, Rare, 10 shillings) — each triples the **Color Crown** fanfare bonus for its target color. Color Crown is a *core mechanic* (not relic-gated): when all 6 wall cells of a color (the color's diagonal `col = (color_idx + r) % grid_size`) are filled in a single round, the player automatically receives `200 × global_multiplier` once per color per round. Crown Triplers multiply that payout by `magnitude` (3.0) per owned copy — i.e., 1 copy → x3, 2 copies → x9, multiplicative stacking:

| Name | Target color |
|---|---|
| Crown Tripler: Cobalt | Cobalt |
| Crown Tripler: Amber | Amber |
| Crown Tripler: Crimson | Crimson |
| Crown Tripler: Emerald | Emerald |
| Crown Tripler: Violet | Violet |
| Crown Tripler: Rose | Rose |

Tribute relics (`TRIBUTE_COLOR_ON_SWEEP`, Common, 5 shillings) — each shard of the target color that gets swept off the cutting tables at draft end (including the "stranded remainder" from the final drafted table, recorded in `DraftManager.pending_discarded_variants`) pays +1 shilling. Wilds are excluded:

| Name | Target color |
|---|---|
| Tribute of Cobalt | Cobalt |
| Tribute of Amber | Amber |
| Tribute of Crimson | Crimson |
| Tribute of Emerald | Emerald |
| Tribute of Violet | Violet |
| Tribute of Rose | Rose |

Patron relics (`PATRON_COLOR_GLOBAL_MULT`, Common, 5 shillings) — each placement of the target color permanently adds +0.05x to the global multiplier (same setter Tidewatcher uses):

| Name | Target color |
|---|---|
| Patron of Cobalt | Cobalt |
| Patron of Amber | Amber |
| Patron of Crimson | Crimson |
| Patron of Emerald | Emerald |
| Patron of Violet | Violet |
| Patron of Rose | Rose |

Sanctum relics (`BOOST_COLOR_MODIFIER`, Uncommon, 7 shillings) — each attaches a `SCORE_MULT` `WallModifier` (magnitude 0.5, badge `x1.5`) to all 6 wall cells of the target color. Stacks with `BONUS_BASE_POINTS` badges from `BOOST_COLOR` Common relics (combined badge sums both):

| Name | Target color |
|---|---|
| Cobalt Sanctum | Cobalt |
| Amber Sanctum | Amber |
| Crimson Sanctum | Crimson |
| Emerald Sanctum | Emerald |
| Violet Sanctum | Violet |
| Rose Sanctum | Rose |

Seed relics (`GRANT_MIRROR_TILES`, Common, 5 shillings) — each drops 3 mirror shards of the target color into the discard on purchase. Mirrors take two slots in a pattern line but compress to fit a 1-slot row:

| Name | Target color |
|---|---|
| +3 Cobalt Mirrors | Cobalt |
| +3 Amber Mirrors | Amber |
| +3 Crimson Mirrors | Crimson |
| +3 Emerald Mirrors | Emerald |
| +3 Violet Mirrors | Violet |
| +3 Rose Mirrors | Rose |

Pyramid-shape relics (Uncommon / Rare):

| Name | Effect | Notes |
|---|---|---|
| Auto-Place 2 | `AUTO_PLACE_RANDOM` magnitude 2 | At the start of each draft, draws 2 shards from the bag and slots each into a random pattern line that can accept it. Tiles with no valid home return to discard. Stacks additively per copy, but rarity is Uncommon (unique). |
| Shrink Bottom Row to 4 | `SHRINK_PATTERN_LINE` line=5 cap=4 | Uncommon. Permanently shrinks the 6-cap pattern line to 4 slots. Effect applies at the next round-start when `_start_new_round` reinitializes the pyramid. |

`SHRINK_PATTERN_LINE` reads `line_index` + `magnitude` (which row to shrink — 0 = top 1-cap, 5 = bottom 6-cap — and the new capacity), plus an optional second pair `line_index_2` + `magnitude_2` so one relic can shrink two lines at once (set `line_index_2 = -1` to leave unused). Multiple shrink relics or pairs targeting the same row pick the smallest cap. The aggregator lives at `RelicManager.get_line_capacity_override` and is consulted by `PatternLineManager.initialize_lines` per line.

## Adding new relics

`RelicManager` does **not** scan directories. To add a new relic:

1. Create the `.tres` under `resources/items/relics/`.
2. Append its `res://...` path to `RelicManager.RELIC_PATHS`.

Missing files log `push_warning("RelicManager: failed to load ...")` rather than failing silently.
