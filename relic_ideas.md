# Relic Ideas

A brainstorm of candidate relics to expand the shop pool. The current pool (`resources/items/relics/*.tres`, indexed in `RelicManagerNode.RELIC_PATHS`) leans heavily on color boosts, score multipliers, and wall-modifier placement. This doc proposes ideas that fill underused gameplay levers — bag/discard, Vadosa, combo state, round-clear payouts — and seeds the empty Legendary tier.

For the live, implemented catalog and the canonical effect-type table, see `shop.md`. Names below are practical / descriptive — they say what the relic does. Rename later if a thematic pass is desired.

> **Last reconciled against `RELIC_PATHS`: 2026-05-25.** Most ideas in this doc have shipped (the Common/Uncommon fillers, x2 Vadosa, Symmetric Placement, the Mirror family, and the IGNITE modifier). Shipped entries are tagged `✅ Shipped (<file>.tres)`; still-open ones are tagged `⏳ Open`. Verify against `RelicManagerNode.RELIC_PATHS` before relying on this tag.

Every entry is tagged either:

- **[reuse]** — drops in with just a new `.tres` and a `RELIC_PATHS` line.
- **[new effect]** — needs a new `RelicEffect.Type` enum value plus a consumer hook (named in the entry).
- **[new modifier]** — needs a new `WallModifier.Kind` plus rendering support in `WallBadgeRenderer`.

`effect_type` integer IDs are deliberately not assigned for **[new effect]** entries — the implementer should claim the next free slot at integration time.

Each entry below is a self-contained block separated by a blank line, so removing one is a single delete.

---

## Common

Cheap, frequently-offered fillers.

- **Line +1 Mult** — `ADD_MULT_ON_LINE` magnitude 1 — **[reuse]** — ✅ **Shipped** (`mig_portic.tres`, "Line +1 Mult")
	Cheaper Line +2 Mult variant that fills the low end of the line-mult curve.
	Stacks additively per copy.

- **Placement +1 Mult** — `ADD_MULT_ON_ADJACENCY` magnitude 1 — **[reuse]** — ✅ **Shipped** (`mig_cadena.tres`, "Placement +1 Mult")
	Cheaper Placement +2 Mult variant.
	Stacks additively per copy.

- **Chosen +3 Base Points** — `PLACE_MODIFIER_CHOSEN` granting `BONUS_BASE_POINTS` magnitude 3 — **[reuse]** — ✅ **Shipped** (`punxo.tres`, "Chosen +3 Base Points")
	Player-targeted base-points cell — the chosen-cell counterpart to BOOST_COLOR's color-wide spread.

- **Random +5 Base Points** — `PLACE_MODIFIER_RANDOM` granting `BONUS_BASE_POINTS` magnitude 5 — **[reuse]** — ✅ **Shipped** (`sembrador.tres`, "Random +5 Base Points")
	Random-cell variant of Chosen +3 Base Points, slightly higher magnitude to offset loss of choice.

- **Chosen x1.5 Score** — `PLACE_MODIFIER_CHOSEN` granting `SCORE_MULT` magnitude 0.5 (`x1.5`) — **[reuse]** — ✅ **Shipped** (`mig_quart.tres`, "Chosen x1.5 Score")
	Weakest chosen-cell mult relic — cheapest entry point into the Chosen x2 Score / Chosen x3 Score ladder.

- **+2 Wild Shards** — `GRANT_WILD_TILES` magnitude 2 — **[reuse]** — ✅ **Shipped** (`eixam.tres`, "+2 Wild Shards")
	Low-magnitude +5 Wild Shards — drops 2 wilds into discard rather than 5.
	Stacks per copy.

---

## Uncommon

Mid-tier; usually unique per run unless the description says otherwise.

- **Auto-Place 4** — `AUTO_PLACE_RANDOM` magnitude 4 — **[reuse]** — ✅ **Shipped** (`aprenent_major.tres`, "Auto-Place 4")
	Stronger Auto-Place 2 — auto-places 4 shards per draft.
	Stacks additively with Auto-Place 2.

- **Chosen +$5** — `PLACE_MODIFIER_CHOSEN` granting `BONUS_MONEY` magnitude 5 — **[reuse]** — ✅ **Shipped** (`portic_auri.tres`, "Chosen +$5")
	Stronger chosen-cell Chosen +$3 — placements on the marked cell pay 5 shillings.

---

## Rare

Build-shaping; usually one or two define the run.

- **x2 Vadosa Bonus** — `VADOSA_MULTIPLIER` magnitude 2.0 — **[new effect]** — ✅ **Shipped** (`lluerna.tres`, "Lluerna", effect_type 33)
	Doubles the Vadosa (full-pyramid) bonus.
	Hook: `ScoreManager.score_vadosa_bonus` reads `RelicManager.get_vadosa_multiplier()` (default 1.0); stacks multiplicatively.

- **+$5 on Round Clear** — `BONUS_ON_ROUND_CLEAR` magnitude 5 — **[new effect]** — ⏳ **Open** (no flat round-clear currency effect exists; the round-clear hook is used by `famines_ledger.tres` as a *multiplier* on `currency_per_clear`, not a flat add — a flat per-clear bonus relic is still unbuilt)
	+5 shillings on every round clear, in addition to `currency_per_clear`.
	Hook: `GameManager.end_draft` round-win branch reads `RelicManager.get_round_clear_currency()` after the standard payout.

- **Force Wild Color** — `WILD_FORCED_COLOR` `target_color = chosen` — **[new effect]** — ⏳ **Open** (no `WILD_FORCED_COLOR` effect; `glassblowers_echo.tres` is wild-adjacent (residuals→wild) but does not override wild adoption color)
	All wilds in the run lock to one player-chosen color when their pattern line completes, regardless of which color they rode in with.
	Hook: `PatternLine.process_completed_lines` consults `RelicManager.get_forced_wild_color()` (returns -1 if none owned, else the locked color); player picks the color via a one-shot picker on purchase.

---

## Legendary

(Originally seeded when the tier was empty. The tier now has content — Refracció below shipped, and Cor del Vitrall covers the all-cells boost.)

- **Symmetric Placement** — `SYMMETRY_PLACEMENT` (boolean) — **[new effect]** — ✅ **Shipped** (`refraccio.tres`, "Refracció", effect_type 27)
	Every wall placement also fills the symmetric cell `(grid_size - 1 - r, grid_size - 1 - c)` if empty, scoring it normally.
	No rebound trigger (the symmetric placement does not itself re-trigger).
	Hook: post-step in `ScoreManager.score_placement`.
	Unique. *(Shipped note: only fires for Cobalt + Emerald, the colors whose natural wall slot is point-symmetric on a 6×6 grid — documented quirk, not a bug.)*

- **All Color Boosts** — auto-grants every BOOST_COLOR effect at once on purchase — **[reuse]** (purchase-time logic only) — ✅ **Shipped (variant)** (`cor_del_vitrall.tres`, "Cor del Vitrall", effect_type 0 BOOST_COLOR — grants +5 base points on *every* wall cell rather than iterating six per-color attachments; same net effect)
	Equivalent to owning all six color relics.
	Implementation: on purchase, iterate `ALL_COLORS` and apply the BOOST_COLOR `BONUS_BASE_POINTS` attachment for each.
	Unique; consumes a single shop slot.

---

## New tile types

Tile variants extend the bag with shards that aren't just one of the 6 colors. Wilds (+5 Wild Shards, First Draw Wild) are the first family. Shards are stored as `int` codes throughout the codebase, so new variants are introduced via integer-offset encoding (see `glass_color.gd` / `GlassCode.cs`): wilds remain `7`; mirrors occupy `101..106` (`base_color + MIRROR_OFFSET`); future variants would claim further offsets (`200..` etc.). Helpers `IsMirror`, `BaseColor`, and `Weight` keep the encoding confined to one place.

### Mirror tiles (implemented)

A mirror tile is a colored shard that occupies **2 slots** of pyramid capacity instead of 1. If a player tries to place a mirror into a row with only 1 slot remaining, it **compresses to fit** — it counts as 1 slot and the extra "half" is silently discarded. Mirrors **score identically** to a normal placement (they're a draft-economy tile, not a power tile). They ride along with their base color when drafted from a cutting table, just like wilds.

Three relics introduce them, exercising all three flavours of color targeting:

- **+3 Random Mirrors** — `GRANT_MIRROR_TILES` magnitude 3, `target_color = 0` — **[new effect]** — ✅ **Shipped** (`atzar.tres`, "+3 Random Mirrors")
	Common. Adds 3 mirrors of a random color (rolled at purchase) to the discard.

- **+3 Cobalt Mirrors** — `GRANT_MIRROR_TILES` magnitude 3, `target_color = 1` (Cobalt) — **[new effect]** — ✅ **Shipped** (`llavor_cobalt.tres` + 5 per-color siblings `llavor_{amber,crimson,emerald,violet,rose}.tres`)
	Common. Adds 3 mirror cobalt shards.
	Demonstration of the fixed-color flavour — clones for the other 5 colors are trivial follow-ups (just new `.tres` files with `target_color` set). *(All six shipped.)*

- **+4 Mirrors (Pick Color)** — `GRANT_MIRROR_TILES` magnitude 4, `target_color = -1` — **[new effect]** — ✅ **Shipped** (`besso.tres`, "+4 Mirrors (Pick Color)")
	Uncommon. Player picks a color via `ColorPicker_Modal`; 4 mirrors of that color land in the discard.
	Esc cancels and refunds the price.

Hook: `RelicManagerNode._apply_on_purchase` dispatches `EFFECT_GRANT_MIRROR_TILES` (id `10`) by `target_color` (positive = fixed color, `0` = random, `-1` = `await ColorPicker_Modal.request`), then seeds the bag's discard with `GlassCode.MakeMirror(base_color)` codes via `BagManagerNode.add_to_discard`. Pattern-line capacity / draft / rendering / wall-placement hooks are baked into the engine — see `PatternLine.add_shards_typed`, `CuttingTable.draft_color`, `DraftPanel._build_circular_table` / `_refresh_pattern_lines`, and `GameManagerNode.end_draft`.

### Other tile-variant ideas (sketches)

Each of these would follow the same encoding pattern (reserve a new offset range, add an `is_*` helper, branch where the existing wild/mirror branches live). Not specced — just signposts. *(Note: the codebase has since shipped further variants beyond mirrors — INFECTED and DUO — see CLAUDE.md "Tile-variant encoding". GOLD/STEEL were prototyped then removed. The sketches below remain unbuilt.)*

- **Anchor** — colored shard that locks the pattern line's color the moment it's placed even if it's the only tile in the line, preventing wilds from pre-locking.
	Hook would live in `PatternLine.current_color` or a new `lock_override` field.

- **Fragile** — a shard that returns to the *bag* (not the discard) on line completion, so it cycles back fast.
	Hook: `GameManagerNode.end_draft` discard branch.

- **Triple** — a colored shard with weight 3, otherwise like a mirror.
	Hook: extend `GlassCode.Weight` ranges; `add_shards_typed` already compresses by remaining capacity.

- **Brittle** — placing this shard on the wall gives no points but completes the line for free (a "throwaway" used for shape, not score).
	Hook: `GameManagerNode.end_draft` placement branch.

---

## New WallModifier kinds (sketch)

A few candidate modifier kinds that would unlock additional relic designs without extending the effect_type enum. Each needs an entry in the `WallModifier.Kind` enum, a render path in `WallBadgeRenderer`, and a consumer somewhere in the placement pipeline.

- **`CHAIN_TRIGGER`** — On placement — **[new modifier]** — ⏳ **Open**
	Placing on the marked cell auto-places one held shard from the next pattern line that can complete.
	Powerful — gate behind Rare.

- **`REFUND`** — On line completion routed through this cell — **[new modifier]** — ⏳ **Open**
	Returns the line's residual (`count - 1`) shards to the bag instead of the discard.
	Slows bag thinning, helping wild-heavy and color-locked builds.

- **`IGNITE`** — On placement — **[new modifier]** — ✅ **Shipped** (granted by `espurna.tres` (chosen-cell) and `espurnejant.tres` (random-cell))
	Re-emits `points_awarded` for every neighbour already on the wall (a one-shot retrigger).
	Pairs with adjacency mult relics.

---

## Untapped levers (appendix)

Systems surfaced from a code survey. **Reconciled 2026-05-25** — several levers below are no longer untapped; status updated inline.

- **Bag refill / discard** — `BagManagerNode` `on_bag_refilled` signal, discard pool size. ~~Open lever.~~ **Now hooked:** `tidewatcher.tres` (`ON_BAG_RESHUFFLE_MULT`) fires on reshuffle; `glassblowers_echo.tres` writes residuals back to the bag as wild.
- **Vadosa bonus** — `ScoreManager.score_vadosa_bonus`. **Hooked:** `lluerna.tres` (x2 multiplier), `vadosas_reliquary.tres` (mirrors-on-Vadosa), `hourglass.tres` (extra draft on Vadosa).
- **Round-clear hook** — `GameManager.round_win_started`. ~~Only awards `currency_per_clear`.~~ **Now hooked:** `famines_ledger.tres` (clear-reward multiplier), `salvagers_lien.tres` (permanent mult per unused draft on clear). A *flat* +$N-on-clear relic is still unbuilt (see "+$5 on Round Clear" above).
- **Combo state** — `ScoreManager.combo_count`. ~~Resets every draft, never read by a relic.~~ **Now read by** `tracadolc.tres` (`COMBO_PLACEMENT_MULT`) and the streak relics. Still resets every draft — the `COMBO_DECAY_PROTECT` enum (12) is reserved but unused (see Counterweight in `new_upgrades.md`).
- **Wall reset / tile recycling** — `GridManager.reset_cells()` returns the released tile array; no relic salvages or reads it. **Still open.**
- **Wild adoption** — wilds adopt the completed-line color; no relic overrides. Force Wild Color hooks here. **Still open.**
- **Cutting-table size** — `CuttingTable` shard count was fixed at `shards_per_factory = 4`. **Now widened by** `wide_table.tres` (`TABLE_CAPACITY_BONUS`).
- **Currency events** — currency gain/loss observability. **Now hooked by** the threshold relics `almsgiver.tres` / `mendicant.tres` (read `GameManager.currency` live in the mult accessor).
- **Pattern-line init signal** — line setup is silent; no relic fires on a fresh round's pyramid. **Still open.**

Each remaining open lever is a plausible target for further relic design without engine work — only an effect-type addition and a localised consumer hook.
