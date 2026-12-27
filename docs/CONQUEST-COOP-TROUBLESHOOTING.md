# Dynamic Conquest co-op: load order diagnostics

The campaign save records its mod list. Co-op reload may restore a different order than the list in options.set. This checker compares the requested profile order with the activation events that the engine actually logged. It does not repair saves, change options.set, or prove that a reload is compatible.

## Recommended setup

1. Close the game on both PCs. Keep backups of existing saves and settings. Avoid testing against a valued campaign.
2. Use exactly the same game build and installed TBOE and Community Patch versions on both PCs. For the first test, disable all additional mods and optional expansions. Activate TBOE first, Community Patch second, optional expansion last (only if both need it).
3. Start an isolated **new** Dynamic Conquest, then test joining, saving, leaving and reloading. Do not start a US campaign: it is unavailable in this patch.
4. If the order changes on reload, a community-reported workaround is to use local copies, not a proven engine fix. The game supports local mods inside its installation's mods folder. With the game closed, copy the contents of the legitimately installed Workshop TBOE folder (SteamLibrary/steamapps/workshop/content/400750/3837084006) to game-installation/mods/3837084006, with mod.info directly under that folder. Copy your legitimately installed Community Patch to game-installation/mods/tboe_ww1_community_patch if not already present. Both names and content must match on host and client. Use a new folder only if absent; never overwrite an existing folder blindly. Leave the originals/subscriptions untouched. Disable the Workshop copies and activate only the local copies in the above order, so the numeric and mod_ID variants cannot be simultaneously active. If both clients use a different local name for the patch, pass that actual ID to the checker with --patch-id.
5. Verify the in-game active list and actual log again. If it still fails, restore the previous active mod set and do not save over the original campaign. We do not claim to control arbitrary save reload order or to guarantee co-op stability. Do not upload or redistribute copied third-party files.

Local directories being supported is confirmed by the game developer: https://steamcommunity.com/app/400750/discussions/0/599645602069875221/ . The local-copy ordering workaround comes from the community and is not yet demonstrated for this patch in co-op.

## Manual read-only diagnostic (Node.js)

From this source folder, while the game is closed:

    node scripts/check-conquest-mod-order.cjs --options "path/to/options.set" --log "path/to/game.log"

If the Community Patch is loaded by a Workshop ID, specify its actual mod_ID or numeric local ID, rather than assuming a published ID. Both variants are normalized for duplicate detection while the raw IDs remain visible.

    node scripts/check-conquest-mod-order.cjs --options "path/to/options.set" --patch-id mod_ACTUAL_ID --expansion optional_actual_id --game-version 1.069.0 --manifest "tboe_ww1_community_patch=path/to/mod.info" --peer-manifest "tboe_ww1_community_patch=path/to/peer/mod.info"

The second command is an illustrative template: replace the example values with the actual IDs and paths on your machine, omit options you do not have. Manifest fields are compared when present, not inferred from filenames. Same manifest/version is not proof of byte-identical mod content. Verify mod files using file hashes or a relative-path SHA-256 manifest prepared locally; do not send the files themselves.

The diagnostic only reads supplied options, log and manifest files, outputs mod IDs/order, optional version fields and warnings, and never opens a save or modifies the profile. It uses no external dependencies. Exit status 0 means no issue detected by this limited checker, 1 means warnings, 2 means invalid/unreadable input. Logs only confirm the final observed active state in the supplied capture, not an unrecorded later reload.

Synthetic regression tests:

    node scripts/check-conquest-mod-order.test.cjs

## Privacy-friendly support report

Please do not attach your full options.set, game.log, save, or personal paths. Send only:

- Game build; TBOE and Community Patch versions/date; DLC and other enabled mods.
- Host and client mod IDs/order, ideally the read-only checker output, after redacting any private local folder IDs.
- Whether this is a fresh campaign or reload, and the exact step where joining/saving/reloading fails.
- Whether the local-copy fallback was tested on both peers, and whether hashes matched.
- Exact short error message, if shown (no private paths, usernames, IP addresses or raw dumps).

## Workshop description snippet

[b]Co-op / Dynamic Conquest[/b]
Please use the same game build and mod versions on both PCs. Activate TBOE (3837084006) first, then Community Patch. Test a new campaign with no other mods before loading an older save.

The game can restore mod lists from campaign saves; co-op load order is not guaranteed by options.set. If the order changes, a community-reported workaround is to use local copies of your legitimately installed mods in the game's mods folder on both PCs, under the same folder names and with identical contents: 3837084006 for TBOE and tboe_ww1_community_patch for the patch. Disable the duplicate Workshop copies, keep the originals/subscriptions untouched, then activate the local copies in order. This is a fallback, not a confirmed fix. Never overwrite your working campaign.

If the problem persists, tell us the game build, mod versions, host/client mod IDs and order, fresh campaign vs reload, and the exact short error. Please do not share full private options/log files or saves.

