# Development review V30 - exact logistical crate cards

V30 is a local review candidate derived from V27. It is an unofficial, temporary, AI-assisted community patch for The Total Battle of Empires 1914-1918 Early Test. No Workshop release is claimed here; limited local runtime verification is recorded below.

## Why this change

Several logistical crates used an unrelated human portrait in Conquest or Skirmish. Looking for a matching supplied unit-card image came up empty. The native Unit Library offered only the vanilla factions; a two-crate registry diagnostic did not change that result. The native editor did display the exact crate, but the available capture was not framed well enough for a card.

The successful alternative used the project's existing native GEM2 visual import pipeline in Blender, without rebuilding a model or modifying a game definition. Working copies of the original visual resources were imported with their original mesh, UVs and material. Cycles rendered static images on the CPU. The imported material resolved the exact original diffuse map and shared native bump/specular maps. The final images were cropped proportionally into the existing card layout; normal, hover, pressed and disabled tonal states follow the existing patch's observed visual convention. Borders, alpha channels and original TGA encoding were preserved exactly.

## Verified changes

- 21 unit-card identifiers, each with three native sizes and four existing visual states (252 image frames).
- Eight existing crate entity references. Their definition, visual mesh, model and material checksums match; there are exactly two distinct original diffuse texture checksums. The French and Italian diffuse bytes match; the other five faction references share their existing native asset variant.
- Both textures were visually reviewed: one warmer wood and one cooler gray wood. Neither displayed a national emblem in the captured view. No new emblem, variant, model or gameplay attribute was invented.
- Formats: portrait_squad 112�140, unit_icon 144�72 and unit_icon_small 112�48. All are native 32-bit type-2 TGA, four existing state suffixes, original outer border ring and per-pixel alpha preserved.
- V27 and V30 package each contain 305 files. Only resource/interface.pak changed; 304 other files are byte-identical.
- The interface archive keeps 49,988 entries. Exactly 252 existing paths were replaced. 49,736 unaffected entries match the original local record, compressed and inflated bytes and CRC. No added paths or collisions.

### Review archive fingerprints

| Item | SHA256 |
| --- | --- |
| V27 source interface archive | 5f1274715ddd170c65dbf8d5e919155e522ed23d6e2a6026f900979ef38587ef |
| Exact crate overlay | be0737f07b9c3977fb33ddbed8892651d00840ab1b43df609850e475b7f42a56 |
| V30 review interface archive | 20286bcf8d7e85fb543c5e77109b1d80da67989aadb8630c7cc94d5ee8571fcf |

## Reproducing the verification

The optional source-only validator, tools/verify-v30-crate-ui.cjs, takes two local archive files already available to the reviewer. It uses Node.js built-ins with zlib.crc32 support (tested locally on Node 26). It neither extracts nor changes game files. It checks both full archive hashes, entry inventory, every preserved record's integrity, the exact 252 target paths, TGA sizes, original alpha and border.

    node tools/verify-v30-crate-ui.cjs <V27-interface.pak> <V30-interface.pak>

The validator passed against the actual review archives. The native model importer and local render generators were used from the existing authorized development setup; those generators are not included here because their local dependency and asset paths are environment-specific. The public source repository contains neither extracted native resources nor rendered images.

## Remaining issues and runtime boundary

- V30 passed visual sheet inspection, complete static archive validation and local Conquest/Skirmish smoke tests. A disposable Belgian Conquest campaign showed the corrected crate cards, selected the matching 3D asset and recruited three of three entries (3000 to 2880 resources) without saving. The French late-war defensive Skirmish preview and a local Namur session also showed the corrected logistical card and its border. These checks do not constitute a complete runtime or cooperative test matrix.
- V29 is a separately isolated loading-banner diagnostic. Earlier A/B alias tests did not fix the oversized checkerboards. V30 deliberately excludes V29. A separately isolated text-only ReadyStatusTeam layout candidate eliminated the checkerboards and overlap in a local match loading test, preserving the coalition names and player flags, but omitted historical coalition graphics and may affect other screens. It was rolled back after the test. The historical banners remain unresolved.
- The latest complementary audit leaves 56 visual IDs across 29 references without a verified matching source card. The four Russian crate IDs previously deferred because of historically inappropriate Soviet emblem art are separately tracked. Avoid placeholder artwork presented as exact imagery.
- No changes were made to gameplay, unit availability, AI, campaign, skirmish rosters, localization, source models or base game installation. The local Community Patch was restored to verified V30 after the temporary diagnostics; original player options were restored.

## Credits and scope

Original TBOE mod and authorized source assets: EmperorOfFinland, teamza12317-teerapat, shutkar92.strelkov and contributing mod creators. Original game and native resources: Barbedwire Studios / Digitalmindsoft and their contributors. The existing GEM2 Engine Tools importer credits BD5456, VegetaBird and Simon; Blender and its contributors provide the CPU rendering workflow.

This document and optional read-only verifier are source-only. No copyrighted game archives, source meshes, materials, textures, screenshots, third-party art or private path data are included. Redistribution permissions for the Community Patch do not imply general redistribution rights.
