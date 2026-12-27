# Local visual development — V24–V26

V20 remains the integrated local release candidate. This document records development work, not a new playable release.

- V25: refined 28 surface maps (27 changed), with the original geometry references unchanged. Texture comparison reviewed.
- V26: 94 changed native-format TGA textures across 14 of 15 decorative preview objects; 117 total TGA files passed format checks. Existing preview geometry and entity definitions were not changed.
- All 15 preview models were reimported into Blender and rendered from two angles (30 renders). These are non-functional visual studies, not validated playable assets. Fine historical details and native rendering still require review.
- The native editor opened on a clean local installation; the new models' visual appearance inside the editor was not confirmed. No battle was started and no map or game save was changed. The temporary preview was removed from the game and the original profile settings restored byte-for-byte.

No dependency art, generated textures, models, private local paths, or game files are included here. The original WW1 mod remains a required dependency. Workshop publication remains on hold pending the upstream creators' permission.

## V27 — isolated decorative preview and locale audit

- Audited four decorative transport meshes in Blender. Three passed the render-profile check with warnings; one displayed eight partial coplanar overlap candidates. An additional exact-coincident-face check found no removable exact duplicates, so geometry was preserved pending a visual review.
- Corrected the visual ground origin of two decorative transport models. The independent re-import places both at zero ground height; geometry, materials and textures remained unchanged. The V27 full local preview contains 280 files and differs from V26 only in two model descriptor files. It is not yet validated in the game engine.
- Re-ran the archived V20 native data regression on the primary test environment: 30 rosters, 2,753 purchase entries and 2,895 active research nodes across ten factions; all validator checks passed. This is a static game-data check, not a runtime test.
- Audited all ten locale directories, with 3,345 contexts shared across the nine translated locales. Every shared context was found in the V20 templates, installed WW1 dependency or native default language archive. No duplicate context or missing translated value in V20. The English doctrine-preview template already exists in the base game, so an extra template was deliberately not integrated.
- Lossless texture RLE trial on 28 decorative transport maps saved only about 1.6 MiB at the chosen threshold, with identical decoded pixels. No encoding change was applied and no FPS gain is claimed.

The archived V20 release candidate remains unchanged. V27 is a local editor-preview development candidate, not an integrated playable release.
