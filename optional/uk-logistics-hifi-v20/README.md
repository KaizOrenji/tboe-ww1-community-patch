# Optional high-fidelity British logistics display art V20 (source only)

Revised original historical visual recreations of the FWD Type B general-service lorry and Peerless covered cargo truck. These are **visual approximations**, deliberately refined using period/reference evidence, not exact historic models or new gameplay implementations. The installed TBOE Berliet noncombat game donor remains the source of the native rig, collision, crew, animation and gameplay behavior; the new exterior display and decorative wheel meshes are original artwork. No original donor assets, generated native meshes, textures, renders or binaries are included. See [visual evidence and provenance](historical-notes.md).

The automatic native-only core and strict exact-model configuration do not enable this workflow. The optional high-fidelity candidate extends the native core, strict Mark IV cosmetic skin, then the optional refined Mark II historical visual candidate. The earlier less-refined UK V19 visual models share the same two identities and must not be installed in this package copy; use this revision **instead** of that earlier variant.

## Requirements and local procedure

- Windows, PowerShell 7.x, Blender 5.2.6, and a separately obtained compatible GEM2 GoH vehicle import/export toolkit providing `gem2_goh_tools.vehicle_io` (not bundled).
- Your own authorized installed game 1.069.0 plus Workshop dependency 3837084006.
- Copy the four art source scripts and historical notes into a fresh private scratch folder. Do not execute in the repository checkout: the art builder extracts local donor files alongside itself and produces private Blender files, textures, mesh exports, final native folders and preview renders.

```powershell
$mod = 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006'
& ./Build-LogisticsArt.ps1 -ModRoot $mod `
    -BlenderPath 'X:\Blender\blender.exe' `
    -ExporterRoot 'X:\gem2-toolkit'
```

This executes the original revised `inspect.py`, `create.py` and `check.py` source. The local validation report verifies two distinct native visual models, unchanged nonvisual donor assets, unchanged rig and collision, and only the DEF model-name substitution. Inspect `validation.json` and the front/rear/right renders; expected final folders are `final/ww1polish_fwd_type_b` and `final/ww1polish_peerless_lorry`.

## Catalog overlay

Use the revised source-only `Build-LogisticsUKHiFiV20.ps1` and `Build-RenderedVehicleIcons.ps1` from [optional logistics V19](../logistics-v19/README.md). Their catalog identities remain `squad_ww1polish_fwd_type_b_con(eng)` and `squad_ww1polish_peerless_lorry_con(eng)`. Point `-ArtRoot` to the revised V20 local scratch directory so the exact revised visual models/renders, not the V19 versions, are used. Build against a private copy of the assembled strict + Mark II candidate; do not merge earlier optional UK V19 assets first.

```powershell
$catalog = 'X:\source-copy\optional\uk-logistics-hifi-v20\Build-LogisticsUKHiFiV20.ps1'
$icons = 'X:\source-copy\optional\logistics-v19\Build-RenderedVehicleIcons.ps1'
& $catalog -ModRoot $mod -PackageRoot 'X:\private-hifi-v20\package' `
    -ArtRoot . -IconBuilder $icons -OutputRoot 'X:\separate-uk-hifi-v20-output'
```

Use a new private output folder. Inspect the generated catalog validation and local art overlay, then merge into another package copy only if validation passes. No original game or upstream mod is altered. The revised art's local development reimport/render checks passed for both variants. The revised local catalogue generator was run against the strict + refined Mark II candidate and its two Conquest identities and four Skirmish entries were validated. The separate public source checkout has not been tested end-to-end from scratch. No actual game-runtime test or claim of exact historical dimensions. Do not redistribute generated local donor-derived content without appropriate permission.
