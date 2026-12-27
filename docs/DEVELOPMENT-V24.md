# Community Patch V24 - integrated review

Status: review candidate, not a released Workshop build. Runtime validation pending.

- 313 package files. 81 changed relative to V22 (60 roster/Lua, 10 era labels, 10 doctrine locales, 1 UI archive); 232 unchanged.
- 49,976 archive entries validated, 4,432 exact replacement frames. The remaining 45,544 compressed records are identical to V22. Archive size 585,419,884 bytes; SHA-256 `71e3b1db6b53152e8440437b556951fe6cb57e31370a755b4e7c6a164c5e7c3d`.
- 92 existing units received authentic source-art corrections/crop improvements, 193 card formats/772 states; 915 card formats/3,660 states received consistent borders. No artificial HD claims: the target dimensions follow the game UI; 166 IDs without exact source art were retained, not fabricated.
- 30 rosters, 3,017 phase-entry IDs preserved. 739 doctrine-exclusive rows, 2,278 common, 83 doctrine choices; 10 localized sets of 166 label/hint contexts. See [doctrine review](RELEASE-NOTES-DOCTRINES.md).
- Mod-load order checker and action-override guard remain optional external, read-only diagnostics. Neither fixes the game engine. Co-op reload requires actual host/client verification.

The local candidate matched all 313 hashes. V22 was backed up before installation. V24 was not launched after the screen-control session ended. Older V20/22 menu tests do not certify V24. Test the latest build before publication. No game assets, logs, personal data or distributed third-party textures are included in this source-only repository entry.
