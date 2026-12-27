# TBOE WW1 - Community Patch (source only)

Unofficial community patch for **Call to Arms – Gates of Hell: Ostfront 1.069.0** and the Steam Workshop mod [The Total Battle of Empires Beta Test (3837084006)](https://steamcommunity.com/sharedfiles/filedetails/?id=3837084006).

This repository contains **build scripts only**. All game and Workshop source material, art, modified localization files, generated unit definitions, converted portraits, archives and distributable builds must be generated locally from your own authorized installed copies. None of those inputs or outputs are required or included in Git. Thanks to the upstream Workshop creators EmperorOfFinland, teamza12317-teerapat, and shutkar92.strelkov for their work on The Total Battle of Empires. This project is independent; it is not affiliated with or endorsed by Barbedwire Studios, Digitalmindsoft, or the upstream mod creators. Upstream game and Workshop assets remain their respective owners' property. Do not redistribute generated archives without appropriate permission.

## Native-only choice (recommended)

The default core build uses exact existing native game models and does not enable approximate local 3D variants. The strict V19 configuration is the native-only core plus the optional [exact-native British Mark IV cosmetic skin](optional/markiv-native-skin-v19/README.md). That local workflow retains original native game geometry, animations, volumes and definition, changing only a cosmetic diffuse skin. It is not enabled automatically. A separate [V20 refined historical Mark II visual candidate](optional/markii-refined-v20/README.md) is available for users who opt into visual recreations; it reuses native Mark I gameplay and is not an exact Mark II model or part of strict V19.

**Experimental historical display-model sources** in `optional/ambulances-v13`, `optional/logistics-models`, `optional/logistics-v18`, and `optional/logistics-v19` are retained as source history for opt-in local experimentation. They are approximate visual adaptations, not exact validated native models. They are not installed, enabled, or recommended for an exact-only configuration. Do not mix them into the strict package. No generated model or texture files are included in this repository.
## Requirements

- Windows, PowerShell 7.x (System.Drawing and .NET ZIP support).
- Node.js 22.15+ (the generator uses built-in CRC32 support; tested on Node 26).
- An installed copy of game 1.069.0, required DLCs for the upstream mod, plus the Workshop dependency 3837084006. Steam App ID 400750.
- At least 12 GB free temporary disk space (multiple locally generated interface archives). Source archives remain read-only.
- The exact upstream beta version used in December 2026; later versions may introduce incompatible data. The generator validates expected structures and can stop if upstream changes.

## Build locally

From the repository in a PowerShell 7 terminal:

```powershell
pwsh -NoProfile -File ./build.ps1 -GameRoot 'X:\SteamLibrary\steamapps\common\Call to Arms - Gates of Hell' -WorkshopMod 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006'
```

Pass a new `-Output 'X:\path\new-build'` directory if desired; default is `./build`. Existing directories are deliberately rejected. The script runs Conquest and Skirmish generators, constructs V3 native menu aliases, generates local text and DDS repairs, creates the V4 campaign card archive, V7 native skirmish cards, V8 native-style category cards, V9 faction-specific infantry grouping, V10 logistics, V11 character groups, V12 support gaps, V14 additional passenger/transport vehicles, V15 armored-car categories, V16 native Garford and armored-car era carry-forwards, repairs coalition flag references and Namur 8v8 metadata/spawn placement, merges isolated outputs, and generates V6 language catalogs. It does not launch Steam or install anything. Outputs are local only. The default source-only core does **not** include V13 experimental local model/texture conversions (ambulances or the British Mark IV cosmetic model); no catalog entries requiring those local-only model assets are enabled by build.ps1. The optional Mark IV catalog script requires a compatible independently prepared local asset and graphics; it is not called by the public build. V16 optional local Fiat 18 BL, Peugeot Type 1525 and Latil TAR model generators are also **not** called or installed by the core build. See [optional local logistics workflow](optional/logistics-models/README.md) for the separate source-only procedure. A later optional [V18 logistics expansion](optional/logistics-v18/README.md) also remains separate and requires the optional V16 logistics overlay first. The [V19 logistics workflows](optional/logistics-v19/README.md) remain optional and follow V18; the Balkan portion additionally requires a compatible independently prepared Ford ambulance overlay; see the [optional V13 ambulance source workflow](optional/ambulances-v13/README.md). The France/Austria medical source workflow is now included.

The source-only pipeline runs all generators and validates inputs as it builds. A fresh isolated build completed through V15, followed by V16 core regression tests on that clean package. Final validation checked 30 rosters, 56 added catalogue IDs, 592 native TGA states, all ten locales (zero missing or duplicate added-unit labels), and 5,958 distinct default localization contexts with no exact duplicates. The ten armored-car era carry-forwards and seven source-backed crew pricing declarations were also verified. See generated `core-validation.json`. The earlier locally generated patch was tested in game for selected features, not across every faction and phase; later V14/V15 additions and custom categories require live game confirmation.

## Install / remove

1. Close the game.
2. Copy the contents of the generated `build/package` folder into a new local mod folder under `<GameRoot>/mods/TBOE_WW1_Polish_Patch`.
3. Activate the original TBOE Workshop mod first and the Community Patch second in Extras → Mods.
4. Start a **new Dynamic Conquest**. Old campaign saves use the prior research layout and may be incompatible. For multiplayer, all players need matching versions and activation order.
5. Remove the patch by deactivating it and deleting only that local mod folder. Do not delete the upstream mod or original game.

## Scope / limitations

- V16 adds the existing native Garford catalogue identity in both modes and carries forward ten verified existing armored-car purchases into missing later Skirmish eras with exact game crew price declarations. The final default locale dedup removes only 19 audited exact duplicate keys, preserving all distinct and case-specific keys.

- V11 adds 24 Conquest character groups and 19 nonduplicated Skirmish groups using existing local breeds. V12 restores period-specific medical/engineering/supply gaps, including 19 Skirmish entries and selected nonduplicated Conquest support entries.
- V14 introduces the existing noncombat Russo-Balt staff car and distinct Ford Model T light truck in both modes. Source-backed availability and labels are verified; the generic BEF car was deliberately omitted because its source model's period is uncertain.
- V15 moves only exact original armored-car entity identities (33 entries in the tested dependency) into a dedicated AC menu, leaving normal VEH transport separate. All group assignments, costs and entity behavior remain unchanged; empty categories are not fabricated. Custom menu layouts still need runtime verification.

- V9 splits the original infantry listing into three formation-based tabs per faction. Example: France national/colonial/expeditionary, UK home/dominions/Indian, Russia core/Baltic/legions. Underrepresented formations remain genuinely small; no duplicate or invented units. Static checks confirm all 90 faction-era-tab combinations nonempty. Custom button names require in-game verification before this feature is considered stable. Other modes, groups and costs are unchanged.

- 10 asset-backed factions, native Conquest technology organisation, era progressions, and separate Skirmish rosters/categories.
- US faction not currently offered because the necessary 1917/18 assets were not present in the tested dependency. No WWII substitute used.
- V3 price correction is Skirmish only, preserving relative cost order. It is not a tested competitive rebalance.
- V4 campaign cards use exact vanilla-compatible 112×140 BGRA TGA frames and locally supplied artwork; unavailable exact pictures may use a nearby matching source.
- V7 uses direct native TGA frames in skirmish menus and accessible native-style pictorial category buttons with subdued labels. V6 adds missing English labels and localized labels for French, German, Spanish, Italian, Polish, Russian, Ukrainian, Turkish and Simplified Chinese. All 2,943 active IDs have validated contexts in all ten locale folders. Historical/model names remain unchanged when appropriate; automated translations need native-speaker review and runtime language switching is not yet verified.
- Only a subset of gameplay has been live-tested. No claimed FPS gains. Do not overwrite your existing saves.

See [CHANGELOG.md](CHANGELOG.md). Report problems with game/mod version, faction, era, steps and a redacted excerpt of the game log.
