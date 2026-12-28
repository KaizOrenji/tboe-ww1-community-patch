> **V44 candidate documentation branch (source only).** The new [UI candidate review](docs/V44-UI-CANDIDATE.md) records independent QA and release limitations. It is not installable, not an update to the historical integrated build below, and contains no generated localization, archive, image, model, or Workshop payload. The separate planned vehicle expansion is not included. Do not treat the historical build instructions as a V44 installer.

# TBOE WW1 - Community Patch (source only)

Unofficial community patch for **Call to Arms – Gates of Hell: Ostfront 1.069.0** and the Steam Workshop mod [The Total Battle of Empires Beta Test (3837084006)](https://steamcommunity.com/sharedfiles/filedetails/?id=3837084006).

This repository contains **build scripts only**. All game and Workshop source material, art, modified localization files, generated unit definitions, converted portraits, archives and distributable builds must be generated locally from your own authorized installed copies. None of those inputs or outputs are required or included in Git. Thanks to the upstream Workshop creators EmperorOfFinland, teamza12317-teerapat, and shutkar92.strelkov for their work on The Total Battle of Empires. This project is independent; it is not affiliated with or endorsed by Barbedwire Studios, Digitalmindsoft, or the upstream mod creators. Upstream game and Workshop assets remain their respective owners' property. Do not redistribute generated archives without appropriate permission.

## One integrated release

The primary build produces a **single Community Patch submod**: native core V16, the exact-native British Mark IV cosmetic skin, refined historical Mark II visual recreation, and revised high-fidelity FWD Type B and Peerless transport visuals. No separate optional mods, overlay merging or per-vehicle activation is needed. The Mark IV skin retains exact existing native geometry and the native model definition. The Mark II and two trucks are high-quality historical visual recreations using original game-native behavior, not exact historic mechanical models. No real-world functional simulation is added.

The `optional/` directory retains individual development sources and provenance only. The release builder automatically invokes the three local art workflows required for the four verified visual assets. Older experimental approximate models, medical variants and unfinished rare-vehicle prototypes are not included in this release; their sources are not gameplay toggles and should not be mixed into the assembled package. They remain development work rather than finished release content.

## Requirements

- Windows, PowerShell 7.x (System.Drawing and .NET ZIP support), Node.js 22.15+ (tested on Node 26).
- Authorized local game 1.069.0, required DLCs for the upstream mod, and Workshop dependency 3837084006 (Steam App ID 400750).
- Blender 5.2.6, a compatible independently obtained GEM2 GoH vehicle import/export toolkit providing `gem2_goh_tools.vehicle_io`, Microsoft DirectXTex `texconv` utility, and Python 3 (Blender bundled Python can be detected automatically, or specify `-PythonPath`). These external tools are prerequisites, not included or downloaded by the build.
- At least 18 GB free temporary disk space. Choose a new private output directory **outside** the source checkout, original game and Workshop mod. The builder writes all intermediate art and final output there; source archives remain read-only.
- The tested upstream beta version from December 2026; later versions may introduce incompatible data. Exact-source validation stops on unexpected inputs rather than silently replacing them.

## Build the complete release with one command

From the repository in a PowerShell 7 terminal:

```powershell
pwsh -NoProfile -File ./build-release.ps1 `
    -GameRoot 'X:\SteamLibrary\steamapps\common\Call to Arms - Gates of Hell' `
    -WorkshopMod 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006' `
    -Output 'X:\TBOE-WW1-community-release' `
    -BlenderPath 'X:\Blender\blender.exe' `
    -ExporterRoot 'X:\gem2-toolkit' `
    -TexconvPath 'X:\DirectXTex\texconv.exe'
```

If needed, supply `-PythonPath 'X:\Python\python.exe'` and `-NodePath 'X:\Node\node.exe'`. The builder runs the native core (`build.ps1`, an internal component), creates the exact skin and three visual recreations in an isolated scratch folder, validates native donor data, builds their catalogues, merges them in dependency order, packs their native interface aliases into the existing archive, and checks prior entries for CRC/length preservation. It finishes with **one** ready-to-use `X:\TBOE-WW1-community-release\package` folder and `release-validation.json`. No manual intermediate merge, individual vehicle installation, or additional mod activation is required. Neither the builder nor the validator launches, installs, or publishes the game or mod.

### Verification status
- **Native editor visual check (27 December 2026):** the V20 FWD Type B and Peerless transport models were placed and rendered on a blank editor map. Separately, all fourteen work-in-progress vehicle maquettes and one trailer were rendered as static decorative objects after uniform art-scale adjustment and conversion of twelve incorrectly labelled PNG textures to genuine TGA. The test overlay was removed and the original local mod activation restored. These maquettes are **not** included as playable units in V20. No battle, gameplay, animation-in-engine, or performance test was performed, and final visual fidelity remains under review.


- The native core was built from scratch through V15, followed by V16 core regression tests on that clean package.
- Each current visual addition was generated locally and validated separately; the four additions were assembled into the current V20 local candidate. The final integrated candidate passed the same read-only release validator: 2,753 Skirmish purchases, 2,895 active research entries including tech, 60 added catalogue IDs, six new icon identities / 72 native TGA states, all ten locales with no missing added labels or exact duplicate contexts, and exactly the four current visual assets. Prior native files/rigs were validated by the individual generators.
- The new unified `build-release.ps1` orchestration has been syntax checked, and its merge routine passed a synthetic regression test, but its entire fresh Blender/extraction/texture conversion/build process has **not** been run end-to-end from scratch in this source-staging pass. The local assembled candidate and final validator are verified; the new single-command clean release is not yet a runtime-tested build. No claim of exact historical geometry for the three recreations, perfect multiplayer balance, or measured FPS gains.
## Install / remove

1. Close the game.
2. Copy the contents of the generated `<Output>/package` folder into a new local mod folder under `<GameRoot>/mods/TBOE_WW1_Polish_Patch`.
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
