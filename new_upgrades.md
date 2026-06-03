# New Upgrade Ideas

Brainstormed upgrades captured from an interactive session. Each entry is one upgrade — name, short pitch, rough mechanics, and which existing system it would hook into.

For the live shop catalog see `shop.md`. For the older brainstorm pool see `relic_ideas.md`. This file is the running list of *newly proposed* ideas from this session.

> **Last reconciled against `RELIC_PATHS`: 2026-05-25.** Entries tagged `✅ Shipped` now exist as real relics; `⏳ Open` are still unimplemented. 13 of the 14 ideas below have shipped — only **Counterweight** remains open. Verify against `RelicManagerNode.RELIC_PATHS` before relying on this tag.

---

- **Counterweight** — `COMBO_DECAY_PROTECT` (boolean) — **[new effect]** — ⏳ **Open** (the `EFFECT_COMBO_DECAY_PROTECT = 12` enum slot is reserved in `RelicManagerNode.cs` but **no relic uses it** — the consumer hook in `ScoreManager.clear_score()` is not wired)
	The `combo_count` no longer resets between drafts within a round; only round-clear / game-over wipes it. Turns the combo lever (now read by Tracadolç, but still reset every draft) into a multi-draft build resource.
	Hook: `ScoreManager.clear_score()` skips zeroing `combo_count` when `RelicManager.has_combo_decay_protect()` returns true; full reset still happens in `ScoreManager.reset()` on new run.

- **Wide Table** — `TABLE_CAPACITY_BONUS` magnitude +1 — **[new effect]** — ✅ **Shipped** (`wide_table.tres`, effect_type 13)
	Cutting tables draw 5 shards each at the start of every draft instead of 4. More variety per table, slightly bigger remainder spills. Stacks per copy (+1 each).
	Hook: `DraftManager._start_new_draft` reads `config.shards_per_factory + RelicManager.get_table_capacity_bonus()` when filling tables.

- **Almsgiver** — `CURRENCY_THRESHOLD_MULT` magnitude 0.5, threshold 20 — **[new effect]** — ✅ **Shipped** (`almsgiver.tres`, effect_type 14)
	While the player holds ≥20 shillings, the global multiplier is increased by +0.5 (applied as a transient read, not a permanent mutation). Drops back when currency falls below the threshold. Encourages hoarding instead of always-buying.
	Hook: `ScoreManager.get_effective_global_multiplier()` (new accessor) adds `RelicManager.get_currency_threshold_mult()` after checking `GameManager.currency`; all multiplier reads go through the accessor.

- **Lantern-Keeper** — `BONUS_MULT_PER_EMPTY_LINE` magnitude 0.1 — **[new effect]** — ✅ **Shipped** (`lantern_keeper.tres`, effect_type 15)
	At each placement, the global mult is read with a +0.1 bonus for every pattern line that is currently empty (`current_count == 0`). Rewards "wide and shallow" play where the player keeps many lines simmering at once.
	Hook: `ScoreManager.get_effective_global_multiplier()` (same accessor as Almsgiver) adds `RelicManager.get_empty_line_mult_bonus() * PatternLineManager.count_empty_lines()`; live read, no mutation.

- **Tithing Coin** — `BONUS_MONEY_ON_LINE` magnitude 1 — **[new effect]** — ✅ **Shipped** (`tithing_coin.tres`, effect_type 16)
	Every completed pattern line pays out 1 shilling on top of its placement score. With six lines per round and 5 drafts, this can total ~10 shillings/round in a steady build — a slow, reliable currency tap that doesn't require a specific cell to be hit.
	Hook: `GameManager.end_draft` inside the `process_completed_lines` loop adds `RelicManager.get_line_currency_bonus()` to `GameManager.currency` after each placement step. Stacks additively per copy.

- **Antidiagonal Lens** — `ANTIDIAG_LENGTH_BONUS` magnitude +2 — **[new effect]** — ✅ **Shipped** (`antidiagonal_lens.tres`, effect_type 17)
	Antidiagonal completions are scored as if the line were 2 cells longer than it actually is, feeding into `AdjacencyScorer.line_completion_bonus(length + 2)`. The short antidiags (length 1–3) become viable scoring targets instead of token bonuses. Doesn't change row/column scoring.
	Hook: `ScoreManager.score_line_completion` adds `RelicManager.get_antidiag_length_bonus()` to `length` when `axis == "antidiag"` before calling the bonus formula.

- **Almanac** — `EXTRA_SHOP_OFFERING` magnitude +1 — **[new effect]** — ✅ **Shipped** (`almanac.tres`, effect_type 18)
	The shop displays 8 relic offerings instead of 7 (one extra hex tacked onto the strip). Stacks per copy. Doesn't change rarity weights — just gives the player more visibility per shop visit.
	Hook: `RelicManagerNode.generate_offerings()` draws `7 + RelicManager.get_extra_offering_count()` without-replacement entries; `ShopPanel._refresh_strip` already iterates `current_offerings.Count`, so no layout change needed beyond fitting the extra hex.

- **Aurifex** — `LINE_COMPLETION_TO_CURRENCY` magnitude 0.1 — **[new effect]** — ✅ **Shipped** (`aurifex.tres`, effect_type 19)
	When a row, column, or antidiagonal completes on the wall, 10% of that line's completion bonus (floored) is paid out in shillings. The bigger the line bonus you build (length × adjacency), the bigger the cash kickback. Stacks per copy.
	Hook: `ScoreManager.score_line_completion` returns the computed bonus; `GameManager.end_draft` reads `RelicManager.get_line_completion_currency_pct()` and adds `floor(bonus × pct)` to `currency`.

- **Pyrelight** — new `WallModifier.Kind = IGNITE` via `PLACE_MODIFIER_CHOSEN` — **[new modifier]** — ✅ **Shipped** (IGNITE mechanic shipped via `espurna.tres` (chosen-cell, effect_type 4) and `espurnejant.tres` (random-cell, effect_type 3); the "Pyrelight" name was not used)
	Placing on the marked cell fires `score_placement` once for every already-filled wall neighbour (one-shot retrigger; the marked cell itself isn't double-counted). A high-adjacency placement can chain a 5-trigger payout.
	Hook: `WallModifier.Kind` gains `IGNITE`; `ScoreManager.score_placement` post-step iterates the placed cell's filled `HEX_NEIGHBORS` and re-emits `points_awarded("placement", …)` for each, with the modifier marked spent in a transient set so re-entry on subsequent drafts doesn't re-fire. `WallBadgeRenderer` adds an "🜂" or "↯" glyph for IGNITE.

- **Wayfarer** — `RELIC_CHOICE_ON_PURCHASE` (boolean, one-shot) — **[new effect]** (purchase-time only) — ✅ **Shipped** (`wayfarer.tres`, effect_type 20)
	On purchase, immediately opens a 3-relic choice picker (drawn from the Common+Uncommon pool, weighted) and grants the chosen one for free. Effectively a "two-for-the-price-of-one" Common that consumes a shop slot.
	Hook: `RelicManagerNode._apply_on_purchase` for this effect type spawns a new `RelicChoiceModal` (mirror of `WallSlotPicker`/`ColorPicker_Modal`) over the shop; the awaited result is the relic to apply via the standard `_apply_on_purchase` path. Esc refunds.

- **Hourglass** — `EXTRA_DRAFT_ON_VADOSA` magnitude +1 — **[new effect]** — ✅ **Shipped** (`hourglass.tres`, effect_type 21)
	When the Vadosa bonus fires (full pyramid at draft resolution), `drafts_remaining` is incremented by 1 *after* the standard decrement, so the player effectively gains a free draft in that round. Stacks per copy.
	Hook: `GameManager.end_draft` — after step 5 (decrement `drafts_remaining`), if the pre-resolve Vadosa check returned true and `RelicManager.get_extra_draft_on_vadosa() > 0`, add the bonus drafts back. Doesn't change the round-clear / game-over branch logic since those evaluate `drafts_remaining` after the bump.

- **Vintner's Press** — `DOUBLE_REMAINDER` (boolean) — **[new effect]** — ✅ **Shipped** (`vintners_press.tres`, effect_type 22)
	When a cutting table draft spills its remainder to the next non-removed table (the no-center-pile rule), each spilled shard is duplicated — a 3-shard spill becomes 6 shards on the receiving table. Doesn't affect spills that go straight to discard (last table case).
	Hook: `DraftManager.draft_from_table` — in the branch that pushes remainder to the next table, if `RelicManager.has_double_remainder()`, multiply the remainder count by 2. The bag's conserve-tile invariant is broken on purpose — the magic is that the bag *grows*.

- **Compass Rose** — `ROW_LINE_MULT` magnitude +0.5 — **[new effect]** — ✅ **Shipped** (`compass_rose.tres`, effect_type 23 `AXIS_LINE_MULT`)
	Adds +0.5 to the multiplier applied specifically to **row** line-completion bonuses (the longest, hardest-to-complete axis). Doesn't touch columns or antidiagonals. Pairs naturally with Antidiagonal Lens for a build that asymmetrically values one axis.
	Hook: `ScoreManager.score_line_completion` multiplies the bonus by `1 + RelicManager.get_axis_mult_bonus(axis)` where `axis == "row"` reads this relic's magnitude (separate accessors per axis). Stacks additively per copy.

- **Mendicant** — `BONUS_MULT_WHEN_POOR` magnitude +1.0, threshold 5 — **[new effect]** — ✅ **Shipped** (`mendicant.tres`, effect_type 24)
	The inverse of Almsgiver: while the player holds ≤5 shillings, the global multiplier reads with a +1.0 bonus. Rewards aggressive spending and "all-in on every shop" play patterns.
	Hook: `ScoreManager.get_effective_global_multiplier()` adds `RelicManager.get_poverty_mult_bonus()` when `GameManager.currency ≤ RelicManager.get_poverty_threshold()`. Doesn't conflict with Almsgiver — both can be active simultaneously, but their thresholds don't overlap.
