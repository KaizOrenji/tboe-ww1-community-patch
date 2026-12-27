# Optional strict native Mark IV cosmetic skin (source only)

The strict configuration for users who want only exact validated native game models is the default core plus this optional British Mark IV cosmetic skin. This changes only an installed game's existing diffuse material/texture, using the original captured Mark IV model geometry, animation, volume files and game entity definition unchanged. It is not a new mechanical model or new behavior. No donor assets or generated textures/models are bundled or redistributed here.

## Requirements

- Windows, PowerShell 7.x, Python 3 (standard library only for the cosmetic PNG conversion), Blender 5.2.6, and a separately obtained compatible GEM2 GoH vehicle import/export toolkit providing `gem2_goh_tools.vehicle_io`.
- Microsoft DirectXTex `texconv` utility, separately obtained through its authorized distribution. It must support `-f BC1_UNORM -m 0` (native DXT1-compatible mipmapped output). The utility binary is not bundled.
- Your own authorized installed game 1.069.0 plus Workshop dependency 3837084006.
- Completed **native-only core V16 package** with no approximate optional V13/V16/V18/V19 model overlays. Work on a private copy, not the original game/upstream mod or repository checkout.
- Copy the six source scripts here to a new scratch folder before running. The source-only art wrapper reads the local installed model archive and writes donor copies and converted textures beside the scripts; do not distribute generated output without appropriate permission.

## Local art and strict catalog build

```powershell
pwsh -NoProfile -File ./Build-MarkIVNativeSkin.ps1 `
    -ModResource 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006\resource' `
    -PythonPath 'X:\Python\python.exe' `
    -TexconvPath 'X:\DirectXTex\texconv.exe' `
    -BlenderPath 'X:\Blender\blender.exe' `
    -ExporterRoot 'X:\gem2-toolkit'
```

This selects the exact installed donor folder `Vehicles/-tank/schwerer_kampfwagen_beute/`, converts the existing local diffuse DXT1 texture to a cosmetic khaki PNG, then returns it to its original DDS layout. Only the diffuse material alias is replaced. Original game entity definition and 40 geometry/animation/volume file hashes must match. The local definition is renamed under the British catalog identity without modifying its contents. Inspect the native preview and `native-skin-validation.json` before proceeding. No 3D geometry is generated or modified.

```powershell
pwsh -NoProfile -File ./Build-StrictMarkIVOverlay.ps1 `
    -EffectiveResource 'X:\native-core-copy\package\resource' `
    -ModResource 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006\resource' `
    -ArtRoot . `
    -Output 'X:\strict-markiv-local-output'
```

This runs the strict catalog generator using the existing donor purchase game values and registered British late-era crew. It creates local research position (13,51) on the tested core tree, one matching purchase entry in each mode, ten locale catalogs, and native card alias output. The strict local balance adjustment affects only this new British catalogue identity: Conquest 3,800 MP and 21 CP, research cost 3; native Skirmish purchase values and all pre-existing donor/peer rows remain unchanged. Review the validation report and merge `patch` only into a separate core package copy, including the native local interface aliases. Never modify original game or Workshop files.

## Verification and limitations

The existing local strict development package was checked against the exact native donor: 40 original geometry/animation/volume files were hash-identical, and the entity definition contents were identical. The cosmetic diffuse DDS has the same 1024×1024, 11-mip DXT1 layout. The portable strict text-only catalog generator was also executed successfully against the isolated native-only V16 core; it selected research row 51, position 13, with ten locale catalogs and four config files, and the final Conquest row matches the strict local development package exactly. The full portable scratch art extraction/texture conversion/reimport/assembly wrapper was not executed in this staging operation, so a fresh end-to-end optional skin rebuild remains unverified. No runtime game test is claimed here.
