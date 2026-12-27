# Changelog

## V20 - One integrated local release
- New primary `build-release.ps1` command builds the native core and merges the exact-native Mark IV cosmetic skin plus the refined Mark II, FWD Type B and Peerless historical display recreations into one generated package. Older approximate/unfinished development models are not enabled.
- Preserves prior packed interface entries, validates locale uniqueness and native frames, and produces one `release-validation.json`. Existing assembled V20 candidate validated at 2,753 Skirmish purchases, 2,895 active research entries, 60 added catalogue IDs, 72 added native TGA states, ten locales and four visual assets.
- Source-only unified orchestration syntax validated; full fresh end-to-end art/toolchain build and runtime testing remain pending. Generated donor-derived content is not included in Git.

## V16 - Native Garford and historically supported existing catalog persistence
- Adds the existing native Garford-Putilov catalogue identity and art to both modes. Ten existing armored-car purchases now carry forward into appropriate later Skirmish periods; seven missing game crew price declarations use exact source-era values. Existing entities and behavior unchanged.
- Final default localization dedup removes 19 audited exact duplicate keys while preserving all distinct contexts and case aliases. The portable core regression test validates 56 new IDs, 592 native icon states, 10 locales, and 5,958 unique default contexts.
- Three optional visual logistics model workflows are separate from the core and are never auto-enabled or distributed as generated model/texture files. See the optional source-only workflow.

## V15 - Distinct armored and non-armored menu categories
- Moves 33 existing exact armored-car asset entries across 11 Skirmish rosters to an AC tab. Tags, groups, prices, AI and all other units remain intact. Eight factions have actual armored-car entries and no empty category is invented.
- 36 aliases (18 faction-specific VEH/AC pictorial card designs); 288 TGA frames checked. Static validation only; live appearance pending.

## V14 - More source-backed transport
- Adds the existing Russo-Balt passenger/staff car and distinct Ford Model T light truck in both modes. Four era-specific Skirmish entries and two Conquest research entries, using registered crew and exact installed model/art. Corrects three erroneous upstream default localization entries and supplies ten locales. Generic BEF car omitted as model period was uncertain.

## V13 - Optional local-only models (excluded from portable core)
- The local experimental model/texture work is not redistributed, bundled, or enabled by the source-only build. The optional catalog utility is provided as source for compatible independently prepared local assets; no source-only build depends on it.

## V12 - Missing support roles
- 19 Skirmish medical, engineering and supply entries. 12 Conquest support and Russian horse logistics additions; avoided 12 redundant Conquest proposals. Existing game entity behavior unchanged.

## V11 - Additional historically grounded unit groups
- Seven character families from existing source assets, 24 new Conquest entries and 19 nonduplicated Skirmish entries. Russian medical teams now recruitable; existing rosters and research prerequisites preserved.
- 288 native card frames and 72 aliases regenerated; no prior icon entries replaced. Live validation pending.

- V10 Conquest: five matching transport and supply vehicles, research entries and ten locale catalogs.
- V9 flags: separate native historical coalition banners assembled from the installed WW1 faction art; Namur 8v8 tested with 15 AI initialized.

## V10 - Existing WW1 transport and supply vehicles
- Added five existing local non-combat logistics identities in Skirmish for Austria-Hungary (Austro-Fiat transport/supply), Belgium (Berliet supply), Russia (Austin transport/supply), using existing crew definitions and actual game entity references. All three native eras populated (15 purchase/AI entries).
- Existing V9 content unchanged. New native artwork only, 60 frames/15 aliases validated; Austin supply uses the corresponding same-family Austin transport image with a SUP marker because exact supply art is unavailable.
- Austro-Fiat wartime trucks and Russian Austin lorries documented; exact Belgian Berliet variant assigned as present in original mod, not independently established as a specific Belgian historical fleet.


## V9 - Faction-specific infantry tabs (live validation pending)
- Split the 1,517 infantry roster entries into three coherent, faction-adapted groups; 917 entries use a new tab, all 30 era/faction rosters have three populated categories. No change to unit composition, IDs, prices, cooldown grouping, AI or doctrine.
- Added native WW1 pictorial category aliases and the engine-specific support_menu preview alias. Archive audit: 160 category frames replaced, 500 new entries, nothing else changed.
- All content generated locally from the authorized dependency. Custom category keys require live validation.


## V8 - Vanilla-inspired WW1 category styling
- Replaced abstract V7 category symbols with locally generated dark pictorial WW1 cards, muted faction flag strips and subtle text labels, matching the native game menu style.
- 150 faction-specific categories, 1,200 native TGA states validated. No changes to purchase unit cards, rosters or campaign.
- Added Namur map name and weather-option translations in all nine supported non-English locales; native 8v8 lobby verified, battle launch pending.


## V7 - Native skirmish cards, category pictograms and Namur 8v8
- Namur: neutralized 25 incorrectly player-owned decorative animals; supplied native 16-player metadata and 8 distinct spawn points per team for Battle Zones and Ammunition. Live test pending.
- Repaired coalition flag paths and localized the doctrine preview heading.
- All 2,609 active skirmish IDs use native 144x72 and 112x48 BGRA TGA frames; 165 previously missing native portrait cards added. Preserved 2,444 existing V4 card IDs.
- 150 faction-specific category aliases with high-contrast symbols and short text labels; no reliance on colour alone.
- Validated all 32,508 frames inside the packed archive. Existing local WW1 art retained where available; no additional generic placeholders needed.
- Generated card examples visually checked; live verification pending.


## V6 — Community Patch and multilingual coverage
- Added native locale folder output for default, fr, de, es, it, pl, ru, ua, tr, ch. Validated 3,186 contexts per locale across 2,943 active IDs; eight added locales use deterministic translated terminology and retain historical proper names when appropriate.
- Added missing French Foreign Legion officer kepi declaration referencing the already installed entity; no copied asset.
- Renamed public display title from Polish Patch to Community Patch without changing internal identifiers or folder names.
- Locale switching and automated translation quality still require live and native-speaker review.


## V5 — Localization coverage
- Added 588 absent English labels and 3,186 French labels; static coverage across 2,943 active IDs. Generated from locally installed data, preserving existing names where available. Live check pending.


## V4 — Campaign portrait repair
- Generated 2,777 campaign card IDs with 11,108 four-state TGA frames and matching native EBM references. All headers/paths statically validated.
- 686 exact/original source cards, 2,090 local V3-derived cards, and one vanilla exact Russian supply crate source. French officer 1914/1915/1916 matched to existing portraits, 1918 to nearest matching officer asset.
- Local source artwork is processed during build, not stored in Git. Live verification remained outstanding when the archive was built.

## V3 — Skirmish polish
- Added 7,422 card aliases and 220 category aliases. Reused existing WW1 images locally.
- Normalized 282 excessive base costs only in Skirmish, mapping prices above 500 MP using a monotonic logarithmic curve, cap resulting from source maximum 15,000 → 2,075 before crew costs; ≤500 unchanged.
- Text corrections, faction/cohort labels and additional visual repairs. No measured FPS claim.

## V2 — Lobby and technology graph
- Added native all-round doctrine and era declarations, removing the empty army selector. France vs Austria in 1918 Skirmish successfully launched; player and AI could purchase units.
- Conquest research gates organized using local links; preserves original available assets and identifiers.
- Corrected known malformed roster identifiers and duplicate records.

## V1 — Initial patch
- Separated campaign and skirmish logic without editing original game or upstream mod files.
- 12 malformed texture-size corrections, preserving the original compressed payload, generated entirely locally.
- Tested the Austro-Hungarian Dynamic Conquest tree and officer unlock.
