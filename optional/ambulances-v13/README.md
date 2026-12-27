# Optional local V13 ambulance workflow (source only)

> **EXPERIMENTAL / exact-only users:** This source workflow generates approximate local historical visual variants, not verified exact native model identities. It is not part of the default native-only core or strict V19 configuration and is not recommended under the exact-only choice.

French Ford T and Italian Fiat 15 medical transport display variants, with six era-specific catalog entries in both modes. The original installed donor rig and game vehicle behavior remain unchanged; display-model conversion does not add healing, supply or other real or gameplay medical mechanisms. No original/game data, donor copies, models, renders or textures are bundled. Do not redistribute locally generated artifacts without appropriate permission.

## Requirements and pipeline position

- Windows, PowerShell 7.x, Blender 5.2.6, and a separately obtained compatible GEM2 GoH vehicle import/export toolkit providing `gem2_goh_tools.vehicle_io` (not bundled).
- Authorized local game 1.069.0 plus Workshop dependency 3837084006.
- A completed core package. This generator's catalog-only step was tested against the clean V16 core. For a build that includes later optional V19 Balkan catalog support, this optional V13 overlay must be merged before Balkan generation. V16 and V18 optional logistics can be built on a separate effective package copy as documented in their folders.
- Copy the source scripts to a **new private scratch directory**. Art generation extracts local donor game model files and writes generated files beside the scripts; never run it in the source checkout or publish those local outputs.

## Build art and catalog overlay locally

```powershell
$mod = 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006'
$blender = 'X:\Blender\blender.exe'
$exporter = 'X:\gem2-toolkit'
& ./Build-AmbulanceArtV13.ps1 -ModRoot $mod -BlenderPath $blender -ExporterRoot $exporter
```

This produces the `fordt-source` and `fiat15-ambulance-source` donor extraction directories, original donor `.blend` working files, separate exports, the Ford transparent preview and Fiat final visual folder with its transparent preview. Inspect the render and validation report before proceeding.

```powershell
$pkg = 'X:\local-core-copy\package'
$overlay = 'X:\v13-local-overlay'
& ./Build-AmbulanceAssetsV13.ps1 -ArtRoot . -InputPackage $pkg -OutputOverlay $overlay
```

The wrapper calls the original `Build-FordAmbulanceOverlay.ps1` catalog generator, checks Ford exported definition and rig against the source, recreates the observed local Ford final folder naming (same original MDL filename; only DEF filename changed), uses the validated Fiat final display folder, and builds native cards for both assets and all six squad IDs. This full wrapper and fresh Blender rebuild are **not executed in the portable staging test**. The catalog-only generator did run successfully against a clean V16 package and produced 10 roster/research files and 20 locale catalogs. The existing locally generated Ford final model was verified byte-identical to the local exporter output for all retained files. The locally generated Fiat validation recorded exact nonvisual donor assets and native reimport. These are development evidence, not runtime game verification.

## Prepare a separate package copy for further optional overlays

Inspect generated results before merging. The local overlay is not a distributable mod. Merge its `resource` (other than `interface/scene`) and `localizations` into a separate copy of the input package, not the original game/upstream mod. The V19 Balkan generator reads rendered aliases **from the package archive**, so pack the generated `resource/interface/scene` entries into the copied package's `resource/interface.pak` using a local ZIP archive update. Preserve all old entries and fail on unexpected duplicate paths. The expected new Ford entity aliases are `interface/scene/{portrait_squad,unit_icon,unit_icon_small}/ww1polish_fordt_ambulance` (four TGA states and EBM each). The analogous Fiat and six squad aliases should also be present. Do not remove prior core archive entries.

For downstream Balkan verification, the effective package must include the Ford native visual DEF and the `squad_ww1polish_fordt_ambulance_16(fra)` / `squad_ww1polish_fordt_ambulance_18(fra)` Conquest and Skirmish purchase templates alongside the native Ford entity card aliases. The portable core does not automatically call this workflow. No AI catalog entries were added by the original V13 generator. No game runtime test is claimed.
