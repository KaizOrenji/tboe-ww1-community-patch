# Community Patch — curated Skirmish doctrines (review only)

## Changes

- The 30 faction/era rosters retain all 3,017 existing source unit IDs. 23 previous doctrine-exclusive rows are unchanged. A further 716 existing rows move from ordinary purchase menus to one native doctrine only; 739 entries become exclusive and 2,278 remain common. The same row never appears in both ordinary and exclusive menus.
- 1,676 ordinary all-round doctrine links were removed or replaced: 1,284 still-common rows lose the unintended link and 392 newly exclusive rows receive their one chosen doctrine. The remaining 324 newly exclusive rows did not have a prior ordinary link.
- 83 selectable faction/era doctrine IDs: 80 have nine curated cards. Three source-scarce exceptions are Russia 1916 (four), Ottoman Empire 1916 (eight), Ottoman Empire 1917–18 (seven). No fictitious units, years or IDs were added to fill these gaps.
- All ordinary menu categories and groups retain at least half their prior entries; supply/medical/officer/engineer groups remain ordinary. Source-family alternatives are retained whenever present. A curated card is available in its designated doctrine, not in every choice simultaneously.
- Native hero-budget point currency and timing schema are used; prior purchase delay/cooldown is never reduced. Non-economy unit record fields, content definitions, models, and Conquest remain unchanged. AI purchase IDs unchanged; only native doctrine/tier metadata on moved rows.
- Ten locale files provide every doctrine ID and its hint (166 contexts per locale); all 60 existing contexts preserved, 106 newly added per locale. The labels companion is required for release.

## Counts by faction and era

| Era | Faction | Total | Common | Exclusive cards by doctrine |
|---|---|---:|---:|---|
| early | AUS | 192 | 156 | irregular: 9, allround: 9, offensive: 9, defensive: 9 |
| early | BEL | 172 | 136 | defensive: 9, allround: 9, irregular: 9, offensive: 9 |
| early | BUL | 130 | 94 | allround: 9, offensive: 9, irregular: 9, defensive: 9 |
| early | ENG | 238 | 202 | offensive: 9, allround: 9, irregular: 9, defensive: 9 |
| early | FRA | 183 | 147 | allround: 9, irregular: 9, defensive: 9, offensive: 9 |
| early | GER | 212 | 176 | irregular: 9, defensive: 9, allround: 9, offensive: 9 |
| early | ITA | 86 | 59 | offensive: 9, allround: 9, defensive: 9 |
| early | RUS | 91 | 64 | defensive: 9, offensive: 9, allround: 9 |
| early | SRB | 94 | 67 | offensive: 9, allround: 9, defensive: 9 |
| early | TUR | 120 | 84 | irregular: 9, offensive: 9, allround: 9, defensive: 9 |
| mid | AUS | 83 | 56 | irregular: 9, offensive: 9, allround: 9 |
| mid | BEL | 92 | 65 | allround: 9, defensive: 9, offensive: 9 |
| mid | BUL | 41 | 32 | allround: 9 |
| mid | ENG | 141 | 105 | offensive: 9, irregular: 9, defensive: 9, allround: 9 |
| mid | FRA | 100 | 73 | allround: 9, offensive: 9, defensive: 9 |
| mid | GER | 100 | 73 | allround: 9, offensive: 9, defensive: 9 |
| mid | ITA | 86 | 59 | offensive: 9, allround: 9, defensive: 9 |
| mid | RUS | 14 | 10 | allround: 4 |
| mid | SRB | 44 | 35 | allround: 9 |
| mid | TUR | 34 | 26 | allround: 8 |
| late | AUS | 80 | 62 | offensive: 9, allround: 9 |
| late | BEL | 78 | 51 | offensive: 9, allround: 9, defensive: 9 |
| late | BUL | 35 | 26 | allround: 9 |
| late | ENG | 124 | 88 | irregular: 9, defensive: 9, offensive: 9, allround: 9 |
| late | FRA | 95 | 68 | defensive: 9, allround: 9, offensive: 9 |
| late | GER | 106 | 79 | allround: 9, offensive: 9, defensive: 9 |
| late | ITA | 94 | 67 | offensive: 9, allround: 9, defensive: 9 |
| late | RUS | 73 | 55 | offensive: 9, allround: 9 |
| late | SRB | 42 | 33 | allround: 9 |
| late | TUR | 37 | 30 | allround: 7 |

## Native evidence and limitations

Four native theme suffixes are used (allround, defensive, offensive, irregular). Vanilla has 7–11 exclusive doctrine_t cards per doctrine, mostly nine. Native roster data also contains some deliberately doctrine-specific ordinary purchase records; this patch intentionally uses a shared common roster plus distinct exclusive hero-currency cards, per the requested policy.
The closed engine exposes no verified Lua/UI declaration of selector enumeration; roster IDs use the same schema as existing native and TBOE custom doctrines. Selector discovery is inferred, not runtime-proven. Effective TBOE Battlezones, Frontlines and Last Stand Lua use IsUnitAvailable before selecting a card, return nil when no candidate is available, and utility advances the iterator and rechecks availability before purchase. The engine is responsible for filtering cards of unselected doctrines. Do not claim that cross-doctrine AI behavior is verified until gameplay testing.

## Merge prerequisites

- Merge the exact 60 roster/Lua files from the doctrine delta into the approved V22/V23 review core (same source SHA on every changed path). Merge the 10 exact doctrine localization files from the companion delta. No interface archive changes are required by the doctrine split: 5,696 existing native card image frames were independently validated at both native sizes, and corresponding EBM entries exist.
- Any thumbnail/date/name delta from a separate task must be merged by path with its own validation; do not overwrite whole packages or undo the tested Conquest selector fix. Never install two competing Community copies.
- The source-only generator and validator can be replayed manually:

    node plan-doctrines.cjs V22_PACKAGE NEW_OUTPUT_DIR
    node build-doctrine-delta.cjs V22_PACKAGE NATIVE_GAMELOGIC_PAK OUTPUT_DIR

No external dependencies. These write only new isolated plan/delta files; they never edit the input package or launch the game. The two scripts reproduced identical plan and validation SHA-256 in an independent replay.

## Runtime smoke test (not completed by this review)

1. Start a fresh local Skirmish with only TBOE and Community Patch. France late: all-round/defensive/offensive, each exactly nine doctrine cards. Switch choices; verify the nine selected cards are absent from ordinary purchase tabs and absent from the other doctrine choices. Common national/foreign/specialized lists must remain available.
2. Austria early: four doctrine options, nine cards each. Switch faction and era repeatedly; verify no empty or duplicated previews and no selector crash. Russia 1916: only all-round, exactly four exclusive and ten common. No incorrect restored date variants.
3. Enter a match with one known selection. Check that regular entries use ordinary purchase currency, selected exclusive entries use the native hero currency and timing, and no card appears twice. Compare after changing doctrine in a new match, not a live save.
4. Run a small AI-enabled match with at least two doctrine choices. Check that the engine does not repeatedly reject unselected doctrine cards or stop purchasing common units. Review short relevant game.log warnings only. Do not overstate the AI result if a test is inconclusive.
5. Verify the French and English UI names and hints; other eight locales are statically checked only. Recheck a fresh regular Conquest selection cycle and a Skirmish launch to catch regressions.

This package is a static candidate only until the coordinator verifies runtime behavior. No installed game files, engine, user saves, or original mod were changed.
