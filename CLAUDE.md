# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**Vadosa** — a roguelike bag-builder that fuses Azul's tile-drafting with Balatro's escalating-blind structure. Built in **Godot 4.6** (GL Compatibility renderer). Targets 1280x720, `canvas_items` stretch, `expand` aspect; landscape orientation on mobile. `setup.md` and `overview.md` are stale design docs — treat them as design intent and always verify against current code. `shop.md` and `scoring.md` track the current relic + scoring implementation and are kept in sync with code changes. The authoritative engine version is `project.godot`'s `config/features=PackedStringArray("4.6", "GL Compatibility")`.

Main scene: `res://scenes/main.tscn`. Entry script: `scripts/ui/UIManager.cs` calls `GameManager.start_new_run()` on `_ready` — the run begins immediately, no main menu.

## Languages: C# + GDScript hybrid

The codebase has migrated almost entirely to C# (49 `.cs` files vs 6 `.gd`). The surviving GDScript files are deliberate and load-bearing — leave them alone unless porting:

- `scripts/core/glass_color.gd`, `scripts/core/game_state.gd` — enum-style constants/types referenced from C# via `GD.Load` / `GetNodeOrNull(...).Get(...)`. C# code mirrors their integer values as constants (search `// GlassColor.Type values` headers).
- `scripts/shop/relic_effect.gd` — Resource `Relic`'s effects array uses GDScript class.
- `scripts/ui/shadow_layer.gd`, `scripts/ui/marble_background.gd` — pure visual.
- `scripts/tools/BakeMarbleNoise.gd` — editor-only tool script for pre-baking the marble noise texture (see PERFORMANCE_AUDIT.md for why).

**Autoload-vs-class-name collision rule.** Every C# autoload class is suffixed `…Node` (`GameManagerNode`, `ScoreManagerNode`, `DraftManagerNode`, `BagManagerNode`, `RelicManagerNode`, `WallModifierManagerNode`) so the C# `[GlobalClass]` symbol doesn't shadow the autoload singleton's `GameManager` / `ScoreManager` / etc. lookup. GDScript code calls `GameManager.foo()` and dispatches against the autoload instance; C# code calls `GetNodeOrNull<GameManagerNode>("/root/GameManager")`. **Never** rename a class to drop the `Node` suffix or you'll break GDScript callsites silently. See `BagManagerNode.cs` top-of-file comment for the canonical explanation.

## Vocabulary

Small glossary — terminology here has drifted more than once, and stale terms leak into design docs. When in doubt, prefer this list over what `overview.md` / `setup.md` say:

- **points** — never "chips". The scoring engine was renamed; `chip_bonus`, `ADD_CHIPS`, `base_chip_value`, etc. are gone.
- **round** — the outer Balatro-style stage. A run keeps escalating until the player fails a draft (no fixed cap; the boss/round-cap pipeline was deleted).
- **draft** — one draft-place-score cycle over the cutting tables, inside a round (`base_drafts_per_round = 5`). Historically "round" was the inner unit; the codebase has fully migrated to "round" = outer, "draft" = inner.
- **relic** — the only shop item class. Replaces the former `MasterTool` / `Solder` / `GlassLevel` trio (all deleted). See `shop.md`.
- **shard** — an unplaced tile (in the bag, on a cutting table, or in a pattern line). A "tile" on the Wall is placed and scored.

## Running the project

- **Desktop:** open `project.godot` in the Godot 4.6 editor and press F5.
- **Engine operations — use the `godot` MCP**: a Godot MCP server (Coding-Solo/godot-mcp) is configured, pointed at `~/DoT/Godot_v4.6.2-stable_linux.x86_64`. For launching the editor, running the project, capturing debug output, or inspecting scenes, prefer MCP tools over shelling out to `godot --headless` or similar.
- **Android APK:** `run_android.sh` (bash) exports via Godot's headless exporter and `adb install`s to a connected device. Because this invokes Godot, **do not run it** unless the user explicitly asks. Env overrides (documented in the script header): `GODOT`, `ADB`, `PRESET` (default `Android`), `BUILD_MODE` (`debug|release`, default `debug`), `PACKAGE`, `DEVICE` (adb serial), `LOGCAT=1` (tail after launch).
- **Engine cache (`.godot/`)** — auto-generated import cache, git-ignored. Editing files under it has no effect; if imports get wedged, have the user delete the directory and reopen the editor. Do not try to "fix" errors by editing it.
- **`class_name` registry quirk.** When you add or rename a `class_name` declaration, headless `godot --headless` runs will fail to resolve the symbol until the editor re-imports the project and refreshes its class cache. If a fresh class isn't being found, run `godot --headless --editor --quit` once (via the MCP) to repopulate `.godot/global_script_class_cache.cfg`, then re-run.

- **C# type-check.** `dotnet build Vadosa.csproj` from the repo root is the fastest way to catch C# errors after editing — no engine reload, ~2s incremental. Use it after non-trivial C# edits before asking the user to run the game.

There is no test suite, lint config, desktop build script, package manager, or `.cursor` / `.github` rules file.

## Canonical references

When touching gameplay tuning or shop content, read these **first** — they track live code, not design intent:

- `scoring.md` — placement / line-completion formulas, per-term breakdown, what `reset()` vs `clear_score()` wipe.
- `shop.md` — relic framework (layout, rarity weights/prices, effect hooks), live relic pool, how to add a new relic.
- `juice.md` — phased game-feel plan (emerald-cut gem look, flick-and-snap line resolution, scoring popups, etc.). Consult before adding or changing visual effects so new juice composes with what's already there.
- `PERFORMANCE_AUDIT.md` — current hot-path inventory + remediation status. Consult before perf work, restructuring the SubViewport/shadow stack, or touching the water/marble/hexagon-gem shaders. The "Top 3 Wins" section is the authoritative todo list for renderer-budget reductions.
- `relic_ideas.md` — design backlog of unimplemented relics; check here before designing a new relic to avoid duplicating in-flight ideas.
- `new_upgrades.md` — sibling of `relic_ideas.md` capturing newer, session-fresh upgrade ideas. Check both before designing a new relic.

CLAUDE.md summarises architecture; `scoring.md` and `shop.md` own the math and content tables. Keep them in sync when you touch the underlying code — don't restate formulas here.

## Autoload singletons

Registered in `project.godot`'s `[autoload]` block. Most UI panels connect to these via signals rather than through a central bus.

| Autoload | Role |
|---|---|
| `GameManager` | State machine (`GameState.Type`), round counter (`current_round`), currency, owns `config`, drives draft resolution via `end_draft()`. |
| `DraftManager` | Cutting tables, `removed_tables` flags, pattern lines, `drafts_remaining`. |
| `BagManager` | Bag + **separate discard pile**. Fisher-Yates shuffle. `draw` pulls from bag; when bag empties mid-draw, it reshuffles the discard into the bag and keeps going. |
| `ScoreManager` | Illumination score, adjacency scoring via `AdjacencyScorer`, global multiplier. Reads mult bonuses from `RelicManager` and per-cell base-point bonuses from `WallModifierManager` (the new home for what used to be "color levels"). Separate `reset()` (new run — wipes global multiplier) and `clear_score()` (round advance + game over — preserves it). |
| `RelicManager` | Relic pool + owned bookkeeping. Loads `resources/items/relics/*.tres` via explicit `RELIC_PATHS`. Rarity-weighted 7-without-replacement draw into `current_offerings`. `purchase()` is async — `PLACE_MODIFIER_CHOSEN` relics await `WallSlotPicker`. On purchase: `BOOST_COLOR` attaches a `BONUS_BASE_POINTS` `WallModifier` to all 6 cells of the target color (one per row, via the `(color_idx + row) % grid_size` formula); exposes `get_adjacency_mult_bonus()` / `get_line_mult_bonus()` / `get_extra_drafts()` for passive mult and draft relics. |
| `WallModifierManager` | Per-cell `WallModifier` stacks keyed by `Vector2i(row, col)`. Survives `_reset_wall()`; cleared only by `start_new_run` via `clear_all()`. Score-mult lookups are read by `ScoreManager.score_placement`; money/infection effects fire from `on_tile_placed` (called by `end_draft` right after `score_placement`). See `shop.md` "Wall modifiers". |
| `DebugLog` | In-game log capture + gear button → `SettingsModal`. Captures `GD.Print` output via a `CapturingLogger` so it can be surfaced on-device (Android) without `adb logcat`. |

## State flow (non-obvious)

`GameState.Type` enum: `DRAFT = 1, SHOP = 3, GAME_OVER = 5`. Integer values are deliberately non-contiguous — they preserve the slots from the original (now-deleted) `MENU/SCORING/BOSS_REVEAL/VICTORY` values so the C# mirrors in `GameManagerNode` / `UIManager` didn't have to churn.

- **Terminology.** A **round** is the Balatro-style stage — runs keep escalating illumination targets indefinitely (no fixed cap; the round-limit + boss pipeline was deleted). Within a round, the player gets `drafts_remaining` **drafts**, each of which is one draft-place-score cycle over the cutting tables.
- **DRAFT** — the workhorse. `GameManager.change_state(DRAFT)` is emitted **both** when a new round starts and at the start of every subsequent draft within the same round. `DraftManager._on_state_changed(DRAFT)` disambiguates via `_current_round_started`:
  - First DRAFT of a round → `_start_new_round()` (drains any stranded partial pattern-line tiles into the discard, reinitializes the 6 lines, resets `drafts_remaining` from config).
  - Every DRAFT entry (including same-round continuations) → `_start_new_draft()` (refills cutting tables, clears `removed_tables`).
  - Pattern lines therefore **persist across drafts within a round** — core Azul behaviour. `GameManager.start_new_run()` calls `DraftManager.reset_for_new_run()` to force the round-init branch on retry.
- **SHOP** — entered on round clear (not the final round). `ShopPanel._on_continue` runs `GameManager.advance_round()` to leave.

`GameManager.end_draft()` is the **async** draft resolver — it `await`s between placements and waits for flyer animations before the terminal state transition. Steps:
1. **Vadosa check (pre-resolve).** If `PatternLineManager.is_pyramid_full()` (every line at its current capacity, relic-shrunk capacities respected), `ScoreManager.score_vadosa_bonus(line_count)` awards `100 × global_multiplier` and emits `points_awarded(term="vadosa")`. `end_draft` then `await`s 1.0s so the celebration beat (centered "VADOSA!" FloatText, gold full-screen flash, heavy shake, gold pulse on every pyramid + wall hex) finishes before the per-line flyers start. See `scoring.md` §3.
2. Iterate `process_completed_lines()` (returns `{line_index, color, count}`). For each entry: emit `line_resolved` (UI spawns a `TileFlyer`), place the tile, score the placement, then check + score row/column/antidiag completions via `ScoreManager.score_line_completion(length, axis, index)`. Route `count - 1` siblings to the discard via `_discard_copies`. If the Wall slot is already filled or the row is out of range, the full stack goes to discard. **Between iterations**, `await get_tree().create_timer(PLACEMENT_STAGGER_SEC).timeout` so each tile lands as its own beat instead of all flyers firing simultaneously.
3. **Tribute sweep (before sweep).** If any `TRIBUTE_COLOR_ON_SWEEP` relic is owned, count undrafted shards by base color from two sources: (a) shards still on the cutting tables, and (b) `DraftManager.pending_discarded_variants` — every shard that already spilled to the discard during the *final* drafted table's remainder (the `next_idx < 0` path in `_finalize_draft`). Both count as "left on a table" from the player's POV; without (b) the auto-end-after-last-draft case would lose the credit entirely. Each shard of a tributed color pays the relic's per-shard shilling rate (wilds excluded). `pending_discarded_variants` is cleared in the next step's `end_draft_phase`.
4. `DraftManager.end_draft_phase()` drains any leftover table shards into the discard. There's no first-player token and no shard pile (no center pile in this rework).
5. Decrement `drafts_remaining`.
6. **Wait for flyers.** If `_pending_line_animations > 0` (counter is incremented in `register_line_animation()` per `line_resolved` emit and decremented when each flyer reports `flight_finished` via `notify_line_animation_done()`), `await _wait_for_animations()` gates the next step. A safety `ANIMATION_TIMEOUT_SEC` timer force-releases if a UI listener never acks (e.g. headless), so the run can't wedge.
7. Emit `draft_scoring_complete(breakdown)` with the per-term breakdown accumulated by `ScoreManager._draft_breakdown` (UIManager renders it as `BreakdownPopup`).
8. Branch:
   - `score >= target` → add currency, emit `round_win_started`, **`await round_win_animation_done`** (gated by a 5s safety timer), then `_reset_wall()`, `ScoreManager.clear_score()`, `change_state(SHOP)`. `_reset_wall` is deliberately deferred until after the await so `DraftPanel._play_round_win` can read the live `RoseWindow` to spawn `WallTileFlyer`s — calling it before would leave the slide-off with empty cell data. `notify_round_win_done()` mirrors `notify_line_animation_done()`.
   - `drafts_remaining <= 0` → `ScoreManager.clear_score()`, `change_state(GAME_OVER)`.
   - Otherwise `change_state(DRAFT)` for another draft in the same round — score is **not** cleared here.

**Score accumulates across drafts within a round** and clears only on round advance, game over, or new run. `ScoreManager.clear_score()` resets `current_score` + `combo_count` only; `global_multiplier` persists, and per-cell `BONUS_BASE_POINTS` wall modifiers (the relic-driven color bonuses) persist on `WallModifierManager`. `ScoreManager.reset()` runs only on `start_new_run`, which also calls `RelicManager.clear_owned()` and `WallModifierManager.clear_all()` so a fresh run starts with no relics, no badges, and a clean global multiplier.

**Per-event scoring signal.** `ScoreManager.points_awarded(amount, term, context)` is the spine of all per-event visual feedback. `term` is `"placement" | "line" | "vadosa" | "crown" | "wall_clear"`; `context` is:
- `"placement"` → `{row, col, color, adjacency, base}` — the wall cell that was just filled, with the adjacency count and per-color base used by the multiplier math.
- `"line"` → `{length, axis, index}` where `axis` is `"row" | "col" | "antidiag"` and `index` identifies the specific line (row index, column index, or `r + c` for antidiag). The UI uses `axis` + `index` to pulse exactly the cells that completed.
- `"vadosa"` → `{lines}` — the line count that was full when the bonus fired. `DraftPanel` shows the centered "VADOSA!" + amount popups and pulses every pyramid + wall hex; `UIManager` drives the gold flash + heavy shake.
- `"crown"` → `{color, multiplier}` — emitted inside `score_placement` when the placed color's 6-cell diagonal fills (the geometric identity of the color, `col = (color_idx + r) % grid_size`). Once per color per round (`ScoreManagerNode.awarded_crowns_this_round` clears on `clear_score`/`reset`). Base bonus is `200 × CROWN_MULTIPLIER stacks × global_multiplier`; relic-gated by Crown Tripler relics (multiplicative). `DraftPanel._spawn_crown_celebration` pulses the diagonal + drops a centered FloatText; `UIManager` adds a color-tinted flash + medium shake.

`DraftPanel` listens for placement + line + vadosa + crown and routes them through the float/pulse pipeline (see Effects). `UIManager` listens for line + vadosa + crown + wall_clear and drives `ScreenEffects.shake` / `flash`. The breakdown popup at end-of-draft reads `ScoreManager.get_draft_breakdown()` (a per-term sum that mirrors `points_awarded`).

`GridManager.reset_cells()` returns the released `Array[GlassColor.Type]` so those tiles can be funneled into `BagManager.add_to_discard` via `_reset_wall()`. This keeps the run's tile count conserved — the main bag is initialized once with `6 × 20 = 120` shards and never re-spawns phantom tiles.

## Drafting model (reworked, non-standard Azul)

- **Cutting Tables** — 6 tables (`factory_count = 6`). `CuttingTable.draft_color(color)` atomically returns `{drafted, remainder}` and clears the table.
- **No center pile.** The `DraftManager.draft_from_table` remainder flows to the **next non-removed table** (wrapping via `_next_table_index`). If no other non-removed table exists (i.e., you drafted the last one), remainder goes straight to `BagManager.discard`.
- **Table removal.** After a draft is committed, the source table is flagged in `removed_tables[]` and hidden from the UI (`_refresh_factories` skips removed indices). Since every commit empties its source, each commit removes exactly one table — so `is_draft_complete()` fires after exactly `factory_count` commits and the draft auto-ends.
- **Pattern Lines** (the "pyramid") — six lines of capacity 1..6 (`pattern_line_count = 6`) in `PatternLineManager`. Placement is **all-or-nothing**: `PatternLine.can_fit(color, count)` requires enough free slots for the entire pending stack; overflow-to-shard on placement is not allowed.
- **Wall-row repeat rule** — `GameManager.row_wall_has_color(row, color)` enforces Azul's "a color can only appear once per row on the Wall". `DraftPanel` gates pattern-line target slots, `_place_in_line`, and the fade-out viability check on it.
- **Deferred commit / no undo.** `DraftPanel` stores the pending pick purely as UI state (`selected_table_index` + `selected_color` + `selected_count`) — clicking a table tile only highlights that color-group and lights up valid target slots on the pyramid; the tiles stay on the table. `DraftManager.draft_from_table` (the side-effecting call that pops the source table, spills remainder, and marks `removed_tables[i]`) runs inside `_place_in_line` right before `pattern_line_manager.place_shards_in_line`. Because nothing is committed until placement, clicking a different group simply updates the highlight, clicking the same group toggles the selection off, and End Draft just clears the preview and sweeps all still-on-table tiles to the discard via `end_draft_phase`. There is no undo snapshot on `DraftManager` and no undo overlay on `DraftPanel`.
- **Pyramid shape is relic-driven.** `PatternLineManager.initialize_lines` polls `RelicManagerNode.get_line_capacity_override(line_index, default_cap)` per line, so `SHRINK_PATTERN_LINE` relics permanently shrink specific rows (Cimal: line 5 → 1, Diadema: line 4 → 2, Pòrtic: line 3 → 3). Capacity changes take effect at the next `_start_new_round` — the run-current draft keeps its existing line shape because shop only opens between rounds.
- **Auto-placed shards.** `AUTO_PLACE_RANDOM` (Auto-Place 2) makes `DraftManager._start_new_draft` draw N shards from the bag right after table fill and slot each into a random pattern line that can accept it (`can_accept_color` + `row_wall_has_color` for non-wilds). Tiles with no valid home are returned to discard rather than penalised on the floor.
- **Wild tiles** — `GlassColor.Type.WILD` shards live in the bag like any other color but are **excluded from `ALL_COLORS`** (so 6-color iteration loops, wall ghost-color math, and `_wall_column` are untouched). Wilds **cannot be drafted alone**: `_select_from_table` rejects a `WILD` selection, and on cutting tables `WILD` shards render via `_make_wild_shard` (frosted-white fill + `✦` glyph, `MOUSE_FILTER_IGNORE`). Wilds **travel with whichever color is drafted** from the same table — `CuttingTable.draft_color(c)` bundles every `WILD` shard into the drafted array alongside the colored matches, and `_select_from_table` adds the table's wild count to `selected_count` so the pyramid target highlight reflects the true draft size. The 1-cap top pattern line is **structurally excluded** from any wild-bearing draft because such drafts always have ≥ 2 tiles. `PatternLine` now stores the actual `Array[GlassColor.Type] shards` (with `current_color` and `current_count` as derived getters); the line locks to the first non-wild shard placed, and `process_completed_lines` returns the real shard array so wilds in a completed line are discarded as wilds (not as duplicates of the locked color). See `shop.md` for the two wild-granting relics.

### Tile-variant encoding

Every shard in bag / discard / cutting-table / pattern-line arrays is an `int` code; `scripts/core/GlassCode.cs` (with GDScript mirror in `glass_color.gd`) is the authoritative helper. Variants are reserved offset ranges:

| Range | Variant | Where it diverges |
|---|---|---|
| `1..6` | Pure colors (COBALT..ROSE) | baseline |
| `7` | `WILD` | rides with any drafted color from its table; adopts the line's locked color when the line completes |
| `101..106` | `MIRROR` (`MIRROR_OFFSET = 100`) | weight 2 in pattern lines, compresses to 1 in tight rows (the extra half is discarded) |
| `201..206` | `INFECTED` (`INFECTED_OFFSET = 200`) | placement stamps a `SCORE_MULT` `WallModifier` on the destination cell (stamps again on every replacement — compounds) |
| `1012..1056` | `DUO` (`DUO_OFFSET + lo*10 + hi`, `lo < hi`) | counts for either of its two colors; pattern-line acceptance set-intersects |

(Offsets `300`/`400` — formerly `GOLD`/`STEEL` — are retired; those variants and their relics were removed.)

**Upgrades are permanent.** When a variant shard is placed on the Wall, the cell stores the full variant code in `GridCell.variant_code` (alongside the base `current_color`), so `GridManager.reset_cells` recycles the upgrade back into the discard intact on round clear — a played MIRROR/INFECTED/DUO is *not* downgraded to a plain color.

`GlassCode.BaseColor` / `ColorsOf` / `Weight` strip the offset and centralise the branching so consumers never reinvent it. To add a new variant: reserve a new offset range, add `Is*` / `Make*` helpers, branch in `BaseColor` / `ColorsOf` / `Weight`, then hook the divergent behaviour into the right pipeline stage — placement (`ScoreManager.score_placement` and the infected-stamp block in `GameManager.end_draft`), the end-of-draft Tribute sweep (`GameManager.end_draft`), pattern-line acceptance (`PatternLine.add_shards_typed`), and rendering (`TileVisuals.Build` plus the per-context decorate helpers in `DraftPanel`). If the variant should persist through wall placement, make sure the full code reaches `GridManager.place_tile`'s `variant_code` arg.

### Hex-grid Wall

The Wall is a **6×6 hex grid** laid out as a parallelogram (row `r` offset horizontally by `r · hex_w/2`), with 6 colors (`GlassColor.Type.{COBALT, AMBER, CRIMSON, EMERALD, VIOLET, ROSE}`). Key geometric implications:

- Ghost color formula: `ALL_COLORS[(c - r + grid_size) % grid_size]`. With 6 colors and `grid_size=6` every cell is fillable (no dead cells).
- Placement formula (unchanged from Azul): `col = (color_idx + row) % grid_size`.
- **Each tile sits on three axes**, not two: horizontal (same `r`), same-column / `\` (same `c`), antidiagonal / `/` (same `r + c`). `RoseWindow.HEX_NEIGHBORS` (6 neighbors) and `AdjacencyScorer.HEX_AXIS_DIRECTIONS` (3 axes × 2 dirs = 6) reflect this.
- Unified line bonus: `AdjacencyScorer.line_completion_bonus(length)` is used for rows, columns, and antidiagonals alike. Row/column lengths are `grid_size` (6); antidiag length varies 1..6 (eleven antidiags total for a 6×6 grid). Exact formula + mult-bonus composition in `scoring.md`.
- **Shared layout helper.** Both `DraftPanel` (live wall) and `WallSlotPicker` (mini-wall preview) use `HexGridLayout.WallCellX` for the parallelogram offset and `HexGridLayout.GhostColorIndex` for the empty-cell color. If you change the projection, edit `scripts/ui/HexGridLayout.cs` once and both surfaces stay in sync.

### Auto-end

Triggered **only after `_place_in_line`** (never after a pick or a generic refresh). `_draft_should_end()` is true when either `DraftManager.is_draft_complete()` (all tables removed — hits after `factory_count` commits) or `_has_viable_placement()` returns false (no color-group on any remaining table fits `can_fit` + `row_wall_has_color` across all pattern lines). Auto-end fires `GameManager.end_draft.call_deferred()`, guarded by `_auto_end_pending` (reset on every state change). The always-visible End Draft button is the manual escape.

## UI architecture

Scripts are partitioned by responsibility: `scripts/core/`, `scripts/drafting/`, `scripts/grid/`, `scripts/scoring/`, `scripts/shop/`, and `scripts/ui/`.

All UI lives under `scripts/ui/` inside a single `CanvasLayer`. `UIManager._show_panel(state)` toggles visibility of every panel from a `state → panel` dict (DRAFT / SHOP / GAME_OVER); the HUD is unconditionally visible.

Panels connect directly to autoload signals — there's no central event bus.

**HUD.** Holds only `RoundLabel` + `CurrencyLabel`. The score and target labels were removed — running score is conveyed entirely by floating popups over the wall and the end-of-draft breakdown popup. `GameOverPanel` owns its own `FinalScoreLabel` and reads `ScoreManager.current_score` directly; don't confuse it with the (now-deleted) HUD score.

### Effects (`scripts/ui/effects/`)

Reusable visual juice — every per-event reaction routes through one of these. All four are spawned by static `spawn(...)` factories and self-clean via `queue_free()` at the end of their tween chain. None of them mutate game state.

- **`FloatText`** — pop-in label spawned over a global Vector2. Pops from 0.35× → 1.30× → 1.0× (`EASE_OUT + TRANS_BACK`), then rises + fades over `DURATION` (0.85s). Used by `DraftPanel` for placement and line popups; sized via `font_size` arg.
- **`TileFlyer`** — animates a `HexagonTile` from a pattern-line cell to a wall cell over 0.25s with a scale bloom. Emits `flight_finished` on land. `DraftPanel._on_line_resolved` spawns one per placement, masks the destination wall cell while in flight (`_animating_wall_cells` keyed by `_cell_key(r, c)`), and on land `_refresh_wall()` + `_flush_pending_floats()` + `GameManager.notify_line_animation_done()`.
- **`BreakdownPopup`** — corner panel that fades in and count-ups each scoring term in turn. Spawned by `UIManager._on_draft_scoring_complete`.
- **`ScreenEffects`** — owns full-viewport flash (`ColorRect` alpha) and CanvasLayer shake (offset jitter). `UIManager` binds it to the parent `CanvasLayer` and drives it from `points_awarded` (line bonus, vadosa) and state changes (SHOP / GAME_OVER).

**Float/pulse queueing pattern.** Because `points_awarded` fires synchronously inside `end_draft` but the corresponding `TileFlyer` is still mid-flight, `DraftPanel` queues popups in `_pending_floats_by_cell` (keyed by `_cell_key`) and flushes them when the flyer lands. The line-tile pulse is triggered from `_spawn_float_for("line")` so it spawns in lockstep with the queued popup. Wall hexes have `pivot_offset = size / 2` set in `_build_wall_cells` so the pulse scale stays centered; `_dismiss_floating_overlays` (called on every state change) kills in-flight pulse tweens and restores each tile's base border via `_reset_wall_hex_pulses`.

### Effects (HUD / round-win / decorative)

Additions beyond the four core effects above. None of these mutate game state; most read autoload signals and self-clean.

- **`IlluminationBar`** — round-target progress bar. Reads `ScoreManager.current_score` / target and animates fill. Conceptually replaces the HUD score label that was removed in favour of float-popup feedback; pair it with the breakdown popup for end-of-draft totals.
- **`NumberTicker`** — count-up animation primitive used by `BreakdownPopup` (per-term roll-up) and the currency label. Use this rather than tween-on-text when surfacing a changing integer.
- **`FallingCoin` / `FallingCoinManager`** — spawned on round-clear currency rewards. Manager owns the spawn cadence and pooling; the coin sprite is the falling unit. Hooked off `round_win_started` / `round_win_animation_done` flow described in the state-flow section.
- **`OwnedRelicsBar` + `RelicIconFactory`** — persistent HUD strip of owned relics outside the shop. `RelicIconFactory` is the shared icon builder; both `OwnedRelicsBar` and `ShopPanel` go through it so relic visuals stay consistent.
- **`WallTileFlyer`** — round-win slide-off animation for placed wall tiles. Pairs with the `round_win_animation_done` await in `end_draft` (see state-flow section): `DraftPanel._play_round_win` spawns the flyers from the live `RoseWindow`, which is why `_reset_wall` is deferred until after that await.
- **`CenterRotationArrow`** — directional indicator effect (currently used for round-clear/win moments). Decorative only.
- **`JuicyButton`** — shared button base with the project's standard press/hover juice. Use instead of plain `Button` so feel stays consistent across panels.
- **`UiPalette`** — central color/font constants. Prefer pulling from here over hard-coding hex values in new UI.
- **Background stack** — `WaterBackground` (water shader), `FishSchool` (boid sim drawn into the UI subviewport), `marble_background.gd` (marble shader on a pre-baked noise texture from `BakeMarbleNoise.gd`), and `shadow_layer.gd` (drop-shadow erosion). This stack is *the* dominant frame cost on mobile — see `PERFORMANCE_AUDIT.md` before adding new fullscreen passes or upping `render_target_update_mode`.

### Hex rendering (`scripts/ui/HexagonTile.cs`)

`HexagonTile : Control` draws a pointy-top hex via `_Draw` (`DrawColoredPolygon` + `DrawPolyline`). Its `custom_minimum_size` is **rectangular**: `(tile_size · √3/2, tile_size)` so the hex fills the control exactly. Consumers set `fill_color`, `border_color`, `border_width` and call `queue_redraw()` on changes — most helpers in `DraftPanel` / `ShopPanel` set these directly on the fresh instance, no setter calls needed. Member names stay snake_case in C# to keep parity with GDScript callsites.

### DraftPanel (busiest, `scripts/ui/DraftPanel.cs`)

- **Layout geometry** — all sizes keyed off `PATTERN_ROW_PITCH = 70.0`. `WALL_CELL_SIZE = PATTERN_ROW_PITCH / 0.75` ≈ 93.3 so wall rows tessellate vertically. `SLOT_SIZE = 68.0` makes pyramid hexes slightly smaller, with each pyramid row shifted down by `(WALL_CELL_SIZE - SLOT_SIZE) / 2` so pyramid hex *centers* align with wall hex centers (top-alignment alone can't center-align unless sizes match).
- **PatternLinesContainer / WallContainer** — both are plain `Control` nodes with children positioned absolutely (not Containers). Tiles set `size = custom_minimum_size` explicitly since plain Control parents don't do layout.
- **Factories** — each table is a `Control` child of the `VBoxContainer` `FactoriesContainer`. First child is a `StyleBoxFlat` `Panel` built by `_make_table_panel` (rounded corners, thin border, `MOUSE_FILTER_IGNORE` so clicks pass through) added via `move_child(panel, 0)` so it draws behind the hexes; the hex tiles are then offset inward by `TABLE_PANEL_PADDING` on both axes. There is no per-table header label. Tiles wrap every 6 within a table using the same parallelogram offset as the wall (`col · hex_w + row_k · hex_w/2`, `row_k · 0.75 · TABLE_SHARD_SIZE`). Color groups may split across wrap rows — no group-contiguity logic.
- **Selection highlight (no commit on click)** — clicking a clickable shard calls `_select_from_table`, which only updates `selected_table_index` / `selected_color` / `selected_count` and rerenders. `_refresh_factories` renders shards whose `(table_idx, color)` match the current selection with a brighter/thicker border via the `highlighted` flag on `_make_clickable_shard`. Every other tile in every other table stays clickable; clicking a different group just swaps the highlight; clicking the same group toggles the selection off. There is no undo overlay — the commit happens in `_place_in_line` and is the only path that actually mutates `DraftManager`'s tables.
- **Sorting + fade-out** — `_refresh_factories` sorts shards by `GlassColor.Type` ascending, groups them, and renders each shard via `_make_clickable_shard` if its whole color-group can land somewhere (`_any_line_fits`) or `_make_faded_shard` (α=0.25, `MOUSE_FILTER_IGNORE`) if not. `_any_line_fits` honours both `can_fit` and `row_wall_has_color`.
- **Pattern-line target slots** — `_refresh_pattern_lines` renders every slot as a `HexagonTile`. Filled slots get the tile fill; empty slots render outline-only (transparent fill — `HexagonTile._draw` skips the polygon when `fill_color.a ≤ 0.001`). A slot is a placement target (clickable + thick bright border) only when the row is a valid target (`line.can_fit` + not `row_wall_has_color`) **and** `slot_idx ∈ [line.current_count, line.current_count + selected_count)` — i.e., exactly the next `selected_count` empty slots the pending stack would fill. The target-slot border uses `GlassColor.to_color(selected_color)` so the highlight matches the color of the shard currently being placed.
- **State-change hook** — `_on_state_changed` clears the pending selection and refreshes the wall. The pyramid target-slot highlight is the sole visual cue for a pending pick.
- **Mouse closures** — when binding per-tile callbacks in a loop, capture the loop variable into a fresh local before the lambda (`int captured_color = shard; tile.GuiInput += (e) => _select_from_table(table_idx, captured_color);`). C# `for (int i = ...)` and GDScript `for` both leak the iterator without this. (`foreach` in modern C# captures per-iteration safely, but the project uses both styles — copy is the safe default.)

### Wall modifiers (badge + picker)

Per-cell modifiers granted by `PLACE_MODIFIER_RANDOM` / `PLACE_MODIFIER_CHOSEN` relics live in `WallModifierManager` (autoload). UI side:

- **`WallBadgeRenderer`** (`scripts/ui/WallBadgeRenderer.cs`) — static helper that paints a single combined badge `Label` onto a `HexagonTile` from an `Array[WallModifier]`. Sums BONUS_BASE_POINTS into one `+N`, SCORE_MULTs into one `xN`, BONUS_MONEYs into one `+$N`, infections into a count; mixed kinds comma-joined. Reused by both `DraftPanel._refresh_wall` (live wall) and `WallSlotPicker` (mini-wall preview) so both stay visually consistent.
- **`WallSlotPicker`** (`scripts/ui/WallSlotPicker.cs`) — code-only `Control` overlay parented to `UI/SubViewportContainer/UISubViewport/UIManager` (sibling of `ShopPanel`), spawned imperatively via `WallSlotPicker.request(parent, relic) -> Vector2i`. Centered `PanelContainer` with a dim `ColorRect` (`MOUSE_FILTER_STOP`) blocking the shop behind. Returns the picked cell via the awaitable `picked` signal; sentinel `Vector2i(-1, -1)` on Esc/Cancel triggers a refund in `RelicManager.purchase`. Not a `GameState` value — keeps `UIManager._show_panel` untouched.

`RelicManager.purchase` is **async** so chosen-mode purchases can `await WallSlotPicker.request(...)`. `ShopPanel._on_buy` therefore also awaits and disables the Buy button across the await.

### ShopPanel (`scripts/ui/ShopPanel.cs`)

- **Layout.** 7 relic hexes in a horizontal zig-zag strip. Even indices (0/2/4/6) sit on the top row, odd indices (1/3/5) on the bottom row offset by `0.75 × HEX_TILE_SIZE` vertically. Horizontal position: `i × X_STEP` where `X_STEP = COLUMN_PITCH / 2`. `COLUMN_PITCH = HEX_W × 1.4` leaves visible gaps between hexes.
- **Placeholder art.** Relic `.tres` files have no `icon` assigned yet. `ShopPanel._make_icon` falls back to a Label glyph (`⬢` for color relics, `×` for adjacency-mult, `≡` for line-mult). Color relics also tint the hex fill with `GlassColor.to_color(target_color)`; mult relics use a neutral dark fill.
- **Select-then-Buy.** Clicking a hex sets `_selected_index` and rerenders the strip with a brighter/thicker border on the selected hex. The detail panel below updates with name + description + cost and enables the Buy button if the player can afford it. No hover-tooltip commit; clicking the same hex again deselects.
- **State coupling.** On entry to `GameState.SHOP`, `_on_state_changed` clears the selection and calls `RelicManager.generate_offerings()`. Purchases fire `on_relic_purchased` which triggers a strip refresh. Continue button runs `GameManager.advance_round()`.

## Data-as-resources

Gameplay tuning lives in `.tres` files, not scripts:

- `resources/configs/default_game_config.tres` — loaded in `GameManager._ready` as `GameConfig`. Current values: `grid_size=6`, `factory_count=6`, `shards_per_factory=4`, `base_drafts_per_round=5`, `pattern_line_count=6`, `starting_currency=10`, `currency_per_clear=5`.
- `resources/items/relics/*.tres` — individual `Relic` resources. The live pool drifts; consult `shop.md` and `RelicManagerNode.RELIC_PATHS` rather than restating the count here.

**Relic loader does not scan directories.** `RelicManagerNode` uses an explicit `RELIC_PATHS` array of `res://...` paths and calls `GD.Load<Relic>()` on each. To add a new relic `.tres`, create the file **and** append its path to `RELIC_PATHS` at the top of `RelicManagerNode.cs`. A missing file emits `GD.PushWarning("RelicManager: failed to load ...")` rather than failing silently.

## Splash / boot

`project.godot`'s `[application]` block disables the Godot boot splash (`boot_splash/show_image=false`, `bg_color` matches `default_clear_color`, `minimum_display_time=0`). The Android system cold-start window is governed by `export_presets.cfg`'s `screen/background_color` — change that alongside if the desktop/mobile look needs to stay aligned.
