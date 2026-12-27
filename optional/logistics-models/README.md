# Optional local logistics model workflow (not enabled in core build)

> **EXPERIMENTAL / exact-only users:** This source workflow generates approximate local historical visual variants, not verified exact native model identities. It is not part of the default native-only core or strict V19 configuration and is not recommended under the exact-only choice.

These six source scripts are separate from the reproducible core. They reproduce local visual interpretations of Fiat 18 BL, Peugeot Type 1525 and Latil TAR using authorized, locally installed game/Workshop donor files. The repository does not include generated models, textures, renders, donor files, binary exports, the third-party importer/exporter or upstream assets. The output remains local and must not be redistributed without appropriate permission.

## Requirements

- Windows, PowerShell 7.x, Blender 5.2.6 (tested by the local development workflow).
- A compatible local GEM2 GoH vehicle import/export toolkit providing `gem2_goh_tools.vehicle_io` (`import_vehicle_folder`, `export_vehicle_folder`). Point `-ExporterRoot` at its Python module root; the toolkit is not bundled here and must be obtained separately through its authorized distribution.
- The same installed TBOE Workshop dependency and game as the core build.
- A fresh separate scratch directory. Copy **only these six scripts** there before running: the first script writes local donor folders, Blender files, textures, exports, final model folders and test renders alongside itself. Do not execute it within the source checkout or share these generated outputs.

## Local workflow

1. Build the ordinary core patch with the root `build.ps1`; keep it unchanged as a fallback.
2. In your separate scratch folder, run the visual pipeline:

```powershell
pwsh -NoProfile -File ./Build-LogisticsArt.ps1 -ModRoot 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006' -BlenderPath 'X:\Blender\blender.exe' -ExporterRoot 'X:\gem2-toolkit'
```

3. Inspect the generated renders and `validation.json`. The scripts validate visually compatible local game rig files, but do not validate actual gameplay.
4. From the scratch folder, run the catalog generator against your completed core package. Choose a new isolated output folder:

```powershell
pwsh -NoProfile -File ./Build-LogisticsCatalogV16.ps1 -ModRoot 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006' -PackageRoot 'X:\core-build\package' -ArtRoot . -IconBuilder './Build-RenderedVehicleIcons.ps1' -OutputRoot 'X:\separate-logistics-output'
```

5. The generated `patch` is a local overlay, not an independent distributable mod. It was designed to be merged after the V16 core; inspect all validation reports, preserve the unmodified core, and test separately. The optional generator has not been rerun as part of the portable core regression test. It does not publish or install anything.
