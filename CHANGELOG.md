# Changelog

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
