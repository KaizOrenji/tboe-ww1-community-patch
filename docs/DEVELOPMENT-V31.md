# Development review V31 — inherited Russian crate cards

The unofficial, temporary, AI-assisted TBOE WW1 Community Patch builds on V30. V31 changes four existing Russian Conquest crate card identifiers (1914–1917): 48 native TGA frames across the original three sizes and four states.

## Source and visual evidence

The exact Russian crate is inherited from the native game entity. The original PLY geometry, UVs, native model and material were imported through the existing GEM2 visual pipeline and rendered statically on the CPU in Blender. Two viewing angles and the original diffuse sheet were reviewed. They show gray-green worn wood and existing stencil markings without the Soviet emblem present in the old UI card. The historical accuracy of the stencil itself is not established; no new flag, insignia, model or texture was fabricated or edited.

The 1916 portrait's four missing gold borders were restored from the existing Russian 1917 portrait's exact outer ring for the corresponding visual state. The remaining 44 borders and all 48 alpha channels match their V30 originals.

## Validation

- Interface archive retains 49,988 paths; exactly 48 replacements and 49,940 unaffected records verified with compressed/inflated and raw-record hashes and CRC.
- The package contains 305 files: 304 byte-identical to V30 and one changed interface archive.
- V30 interface SHA256: 20286bcf8d7e85fb543c5e77109b1d80da67989aadb8630c7cc94d5ee8571fcf
- V31 interface SHA256: 9a61429dc95afe8417be00b17e8cb66ae6925bcd23155244c652ab483777cd6b
- Exact review overlay SHA256: 8b7ed5cebe470e96df7fb311f8fbc8e0d94a0b25d8566e51c10c283418d8ce85

### Local runtime verification

A local test successfully opened a disposable Imperial Russian Conquest against Austria-Hungary. Four crate cards were visible with correct borders (three locked and one normal). The crate preview opened; recruitment succeeded 3/3, and the displayed resource total changed from 3000 to 2880. The campaign was not saved; the game was closed and the original profile was restored. V31 was then superseded locally by the validated French V32 test below. This single smoke test is not a general stability guarantee.

## New issue found during runtime

The 1914 crate card title was correct in French, but its component preview still displayed the Soviet-era native label. The cause was confirmed by the exact context desc/entity/inf_crate_rus: V31's English template already supplied a Russian title, while the French native translation still provided the Soviet title and the patch had no localized override for this entity context.

An isolated V32 localization-only candidate changes the single default message to Russian Supply Crate, French Caisse de ravitaillement russe, and adds matching single-context overrides for all other eight existing translated locales. No model or gameplay changes; the native key is shared, so the neutral title deliberately avoids claiming a specific era or regime. The override affects the key only while the patch is active and leaves the original game files unchanged. A separate disposable Russian Conquest in V32 confirmed the French component label now reads Caisse de ravitaillement russe. The four crate cards and preview remained intact; recruitment again succeeded 3/3 with resources 3000 to 2880. No campaign was saved, the game was closed, and original player options were restored. Only the French runtime was exercised; the other eight translated overrides and English template were verified statically.

The optional read-only validation script is available as tools/verify-v32-crate-localization.cjs and takes two locally owned review package roots.

    node tools/verify-v32-crate-localization.cjs <V31-package> <V32-package>

## Remaining scope

56 other visual IDs remain without a verified matching source card. The coalition loading-banner defect remains unresolved: previous alias/loose-file tests failed; a text-only fallback removed the checkerboards but also the desired flag imagery and was not integrated. No static approximation or shared-layout change is represented as a historical flag fix.

Credits: EmperorOfFinland, teamza12317-teerapat, shutkar92.strelkov and contributing TBOE authors; Barbedwire Studios / Digitalmindsoft and contributors for original native resources; BD5456, VegetaBird and Simon for GEM2 Engine Tools; Blender contributors. The source-only repository contains no native game assets, textures, screenshots, archive bytes or private paths.
