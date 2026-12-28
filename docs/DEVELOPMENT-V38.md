# V38: verified French menu regression correction

V38 retains the 202 confirmed French regiment labels from V36 and 144 category TGA replacements from the independent V37 visual review. V37 integrated was rejected in cold-launch testing because the French main menu and confirmation dialog displayed English. The standalone, one-entry French dlg_frontend.po apparently replaced the native same-path catalogue rather than merging its individual key. V38 omits that file; Very High intentionally remains English. No native game file or economy value was changed.

## Static validation

- Integrated V35 and V38 each contain 431 files; 429 are byte-identical, two replaced, no additions or removals relative to V35.
- French legacy catalogue: 202 existing msgstr substitutions with exact original context/source and variant numbers preserved; remaining 2,984 entries unchanged.
- Interface archive: 49,988 entry paths, 49,844 unchanged, 144 native TGA frames changed. Original borders, alpha, fixed native metadata and flag/label areas preserved.
- Archive SHA-256: 07f9683d7011debc090f8bc8ff088271d88ea2d8604bfec1a1d6b50512739770.
- The V37→V38 difference is only the omission of the failed partial French catalogue, archived separately for rollback evidence (not part of the accepted patch).

Run the included standard-library Python verifier against the exact integrated V35 and V38 package directories. It reads only and verifies exact file hashes, localization substitutions and archive entries. No game assets or binaries are provided here.

## Runtime validation

Cold launch confirmed French ACCUEIL / SOLO / QUITTER and confirmation dialog CONFIRMER / OUI / NON. The local Namur late-era UK lobby showed the corrected irregular category art and Gurkha, Canadian and 2nd ANZAC regiment labels. German Conquest against Belgium, day one, displayed corrected Danish, Tatar, Finnish Jager and German labels. No battle was started and no campaign saved; the original player profile was restored and the game closed. Other locales are not claimed as runtime tested.

Rollback to the exact integrated V35 package, never overwrite base game files. Original TBOE team credited; this is an unofficial AI-assisted companion patch.