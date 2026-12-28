# V35 — exact portraits and multilingual text

This unofficial community patch update combines two independently reviewed changes, preserving V34 and its Russian portrait corrections.

## Portraits
89 additional cards had a demonstrably incorrect character image. Their own explicit breed portrait references were checked against existing native portrait images and their exact IDs and members in both Conquest and Skirmish. Examples include French Chasseurs à pied/alpine units, Belgian field gendarmerie, German battalions and British/Commonwealth units. Several early-period cards displayed later-period characters rather than their own declared portrait; 12 Gurkha/Army Reserve cards showed only an emblem instead of the native member portrait.

- France 4, Belgium 2, Germany 46, UK/Commonwealth 37.
- 3 UI formats × 4 states × 89 cards = 1,068 TGA. Native dimensions, alpha, borders, fixed headers and EBM references retained.
- Existing correctly matched portraits and legitimate repeats unchanged. Uncertain references, convoy/equipment cards, 92 Austrian cards without exact source images in this review and five ambiguous IDs excluded.
- Does not claim new HD textures: source resolution and native UI dimensions are retained.

## Localizations
Eight additional existing locales (de, es, it, pl, ru, ua, tr, ch) receive 33 regiment corrections and 159 missing detail translations per locale: 1,536 context changes total. Eight existing text files replaced, 104 added. Default/English and French remain unchanged from V34; common role labels not altered. No gameplay data or roster changes.

## Verified package
Base V34 archive SHA-256: ff09754f83caf3e826c898ab5a8132ea50533030c592f54720dfbc02da7badc6.
Integrated V35 archive SHA-256: 5589c8cba697ee5049748d76918c5a1da71ea3520d3575b5c42841a9f13e2ae5.

Compared to V34, 431 files total: 318 unchanged, 9 replaced (eight locale texts, one interface archive), 104 new locale texts, zero removed. Interface archive: 49,988 entries, 1,068 changed and 48,920 unchanged (raw ZIP local records as well as decoded CRC and SHA). Fixed metadata preserved, EBM and all unapproved paths untouched. Relative to the independent language candidate, only interface.pak changes.

Reproduce the read-only verification with `python verify-v35-integrated.py BASE_PACKAGE CANDIDATE_PACKAGE` and V35-delta-hashes.json alongside the script. Only path/hash metadata are provided here, no upstream art or binary data. Runtime validation is separate; at build completion it had not been performed.
## Subsequent local runtime smoke test (28 December 2026)

The exact integrated V35 package was installed locally after comparing all 327 prior files and all 431 candidate files against the manifest. A cold launch of GOH 1.069.0 reached the main menu. Local Namur Skirmish preview, UK late war irregular category II, displayed Gurkha portraits with native borders rather than an emblem. UK early war offensive category I showed Army Reserve character portraits. A new unsaved German-vs-Belgian Conquest reached day 1 and displayed Danish and Finnish regiment cards and their locked-state borders; successful opening only, no research, recruitment, battle or save. Some French labels are still mixed-language. Game exited normally, no test save remained, and the original profile was restored byte-for-byte. The eight locale changes are validated statically, not individually tested in-game. No co-op guarantee, no claim of complete visual or language coverage, and no Workshop publication.