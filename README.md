# TBOE WW1 - Community Patch (source only)

Unofficial community patch for **Call to Arms – Gates of Hell: Ostfront 1.069.0** and the Steam Workshop mod [The Total Battle of Empires Beta Test (3837084006)](https://steamcommunity.com/sharedfiles/filedetails/?id=3837084006).

This repository contains **build scripts only**. All game and Workshop source material, art, modified localization files, generated unit definitions, converted portraits, archives and distributable builds must be generated locally from your own authorized installed copies. None of those inputs or outputs are required or included in Git. Thanks to the upstream Workshop creators EmperorOfFinland, teamza12317-teerapat, and shutkar92.strelkov for their work on The Total Battle of Empires. This project is independent; it is not affiliated with or endorsed by Barbedwire Studios, Digitalmindsoft, or the upstream mod creators. Upstream game and Workshop assets remain their respective owners' property. Do not redistribute generated archives without appropriate permission.

## Requirements

- Windows, PowerShell 7.x (System.Drawing and .NET ZIP support).
- Node.js 22.15+ (the generator uses built-in CRC32 support; tested on Node 26).
- An installed copy of game 1.069.0, required DLCs for the upstream mod, plus the Workshop dependency 3837084006. Steam App ID 400750.
- Approximately 3 GB free temporary disk space. Source archives remain read-only.
- The exact upstream beta version used in December 2026; later versions may introduce incompatible data. The generator validates expected structures and can stop if upstream changes.

## Build locally

From the repository in a PowerShell 7 terminal:

```powershell
pwsh -NoProfile -File ./build.ps1 -GameRoot 'X:\SteamLibrary\steamapps\common\Call to Arms - Gates of Hell' -WorkshopMod 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006'
```

Pass a new `-Output 'X:\path\new-build'` directory if desired; default is `./build`. Existing directories are deliberately rejected. The script runs Conquest and Skirmish generators, constructs V3 native menu aliases, generates local text and DDS repairs, creates V4 campaign card archive, V7 native skirmish cards and V8 native-style category cards, repairs coalition flag references and Namur 8v8 metadata/spawn placement, merges isolated outputs, and generates V6 language catalogs. It does not launch Steam or install anything. Outputs are local only.

All source scripts pass syntax checks. A clean local build was independently reproduced through V5, and V6 was generated and merged on the same isolated build. V7 was separately generated and statically validated from the V4 portrait archive. The earlier locally generated patch was tested in game for key features, not across every faction and phase.

## Install / remove

1. Close the game.
2. Copy the contents of the generated `build/package` folder into a new local mod folder under `<GameRoot>/mods/TBOE_WW1_Polish_Patch`.
3. Activate the original TBOE Workshop mod first and the Community Patch second in Extras → Mods.
4. Start a **new Dynamic Conquest**. Old campaign saves use the prior research layout and may be incompatible. For multiplayer, all players need matching versions and activation order.
5. Remove the patch by deactivating it and deleting only that local mod folder. Do not delete the upstream mod or original game.

## Scope / limitations

- 10 asset-backed factions, native Conquest technology organisation, era progressions, and separate Skirmish rosters/categories.
- US faction not currently offered because the necessary 1917/18 assets were not present in the tested dependency. No WWII substitute used.
- V3 price correction is Skirmish only, preserving relative cost order. It is not a tested competitive rebalance.
- V4 campaign cards use exact vanilla-compatible 112×140 BGRA TGA frames and locally supplied artwork; unavailable exact pictures may use a nearby matching source.
- V7 uses direct native TGA frames in skirmish menus and accessible native-style pictorial category buttons with subdued labels. V6 adds missing English labels and localized labels for French, German, Spanish, Italian, Polish, Russian, Ukrainian, Turkish and Simplified Chinese. All 2,943 active IDs have validated contexts in all ten locale folders. Historical/model names remain unchanged when appropriate; automated translations need native-speaker review and runtime language switching is not yet verified.
- Only a subset of gameplay has been live-tested. No claimed FPS gains. Do not overwrite your existing saves.

See [CHANGELOG.md](CHANGELOG.md). Report problems with game/mod version, faction, era, steps and a redacted excerpt of the game log.
