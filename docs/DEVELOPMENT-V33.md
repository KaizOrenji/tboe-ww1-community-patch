# Development review V33 — focused French language polish

This is an isolated local review candidate derived from V32, an unofficial, temporary, AI-assisted TBOE WW1 Community Patch. Limited local runtime validation was performed with its integrated V34 candidate; no public Workshop release is claimed.

## Scope

The locally tested Russian Conquest list revealed awkward generated titles with untranslated common roles, faction names and regiment wording. The component detail for a standard infantryman also fell back to English.

V33 restricts the revision to exact, reproducible source-text patterns. It changes no game rules, unit definitions, model resources, pictures, campaigns or identifiers. Proper designations, faction references, displayed years, ordinal numbers and numeric variants remain intact.

- 95 existing French common-role/faction labels corrected (55 engineer, 32 officer and eight medic contexts).
- 33 existing numbered regiment labels corrected (27 Czech and six Siberian contexts). The exact original source uses Czech as the nationality, so the French wording does not infer a different historical nationality.
- 159 missing French component details added, covering the exact existing bracketed Infantry/Rifleman source pattern in 13 original source label files. These labels preserve the original faction adjective and displayed year.

Examples: Officier russe 1 (1914); 1er régiment tchèque - 1 (Russie, 1914); Fusilier d'infanterie russe (1914).

No general search-and-replace was used. More complex mixed-language phrases and proper names outside these patterns remain to be reviewed individually.

## Static validation

- 287 distinct French context deltas.
- One existing French file changes exactly 128 translation values; all 3,186 legacy contexts and source messages remain. Reversing the selected changes reproduces the original text byte-for-byte, so the 3,058 unaffected contexts are unchanged.
- 13 new UTF-8 no-BOM French detail translation files. All 159 added contexts and source messages were independently compared with the authorized original TBOE source. Three had identical duplicate occurrences upstream; the effective V32 template and V33 French translation each have a single context. No new duplicate contexts.
- 314 source package files, 327 candidate files. 313 existing files byte-identical; only one existing French localization file changed and 13 French files were added.
- All nine other localizations, gameplay and graphic files remain unchanged.
- Interface archive SHA256 remains 9a61429dc95afe8417be00b17e8cb66ae6925bcd23155244c652ab483777cd6b, identical to V32.

The prior French audit covered 4,346 single-line contexts across 12 files and found no empty translated labels, triple-question-mark placeholders or replacement-character corruption. This does not establish that all French phrasing is correct.

## Reproducing the verification

The source-only script uses Node.js built-ins and two local review package directories. It recreates the bounded patterns from the reviewer-provided V32 source, compares the full package file inventory and fingerprints, checks every expected translation byte sequence and verifies that all 287 affected contexts have exactly one French entry. It does not contain original source files, a table of their contexts, or extracted game data. It writes nothing.

    node tools/verify-v33-french-labels.cjs <V32-package> <V33-package>

The script is intended for the two exact local review packages. The original source-archive proof was separately completed during development; the portable verifier confirms the supplied V32 template links and the V33 delta.

## Runtime boundary and remaining work

V33 was tested as part of the integrated V34 package. A disposable Russian Conquest displayed the corrected French officer, Czech regiment and Siberian regiment titles and the component detail Fusilier d'infanterie russe (1914). In the local Namur Skirmish lobby, late-war Russian category II displayed the translated Czech titles. These were UI smoke tests; no match was launched or campaign saved. The original player profile was restored. Other languages were not modified in V33; the remaining complex mixed labels still need review. The remaining unresolved visual IDs and historical loading-banner issue are separate tasks and are not represented as fixed.

Credits: EmperorOfFinland, teamza12317-teerapat, shutkar92.strelkov and contributing TBOE authors; Barbedwire Studios / Digitalmindsoft and contributors for original native resources. This source-only note and verifier include no original game assets, native localization files, private user paths or screenshots.
