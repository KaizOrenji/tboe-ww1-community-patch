# V27 visual consistency review

A data-only review candidate for the unofficial, temporary, AI-assisted TBOE WW1 Community Patch. This is a development record, not a Workshop release announcement.

- Audited 166 previously unmatched unit-card identifiers.
- Replaced 696 existing native-format UI image frames across 60 distinct identifiers, using verified matching source artwork or exactly matching native entity imagery where appropriate. No invented lookalikes or new game models.
- Retained 11 plausible convoy cards rather than substitute a different composition. Eight matching cards needed no change; two identifiers had been repaired in V25/V26; four additional reviews required no byte change.
- 77 identifiers still lack a verified exact image: 65 show a human portrait or unrelated subject, two show an inappropriate faction emblem, and ten show plausible convoy/vehicle artwork without exact composition proof. Four additional Russian crate identifiers are blocked by historically inappropriate Soviet emblem art. These are not claimed as fixed.
- The French K17 card and thin border confirmed in V26 are preserved.

## Static validation

- 305 package files; 304 byte-identical.
- 49,988 interface archive paths; 696 replaced, 49,292 unchanged as exact local records, compressed contents, uncompressed contents and CRC. Zero added paths, duplicate names or collisions.
- All gameplay data, campaign/skirmish rosters, doctrine choices and localizations unchanged. Input package preserved.

## Runtime scope and unresolved issues

- V24 completed a local Namur 8v8 test with 16 players and a French recruitment check. Conquest faction selection worked for all ten factions; a disposable Ottoman session exercised research, unlock and recruitment.
- V26 showed the corrected K17 card and its border in the French late-war defensive doctrine. Actual local match opened and was exited cleanly.
- Two V27-derived isolated diagnostic archives, A and B, both opened a local Namur session; A also recruited an eight-member French squad. Neither restored coalition loading banners: both retained oversized checkerboards. In-game coalition flags were visible. These diagnostics are not retained as fixes.
- The exact V27 archive itself has not completed an independent comprehensive runtime matrix. The visual asset audit is not a guarantee of combat, AI or cooperative stability. Cooperative save/load needs another client.
- Remaining incorrect portraits need accurately matched source or verified editor-rendered images, not approximate substitutions.

## Distribution

The patch depends on the original mod. This source-only development record contains no third-party art, game archives, player records or personal filesystem details. Do not copy or reuse third-party artwork outside the authorized patch context.
