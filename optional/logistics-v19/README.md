# Optional local logistics expansions V19 (source only)

> **EXPERIMENTAL / exact-only users:** This source workflow generates approximate local historical visual variants, not verified exact native model identities. It is not part of the default native-only core or strict V19 configuration and is not recommended under the exact-only choice.

These separate source workflows cover three completed local batches: British FWD Type B and Peerless transport; German open-bed Daimler lorry; Bulgarian Fiat-family and Benz-family cargo trucks plus Serbian Ford-family ambulance recruitment. The art folders contain procedural display-model source only. This folder contains no generated models, textures, renders or archives, no installed donor assets, and no third-party exporter binary. Do not redistribute locally generated donor-derived output without appropriate permission.

The completed medical France/Austria source workflow is included as a separate final optional step below. No decorative prototypes or Holt tracked tractor are included; the latter lacks a verified matching native noncombat asset.

## Requirements and order

- Windows, PowerShell 7.x, Blender 5.2.6 (local developer version), and an independently obtained compatible GEM2 GoH vehicle import/export toolkit providing `gem2_goh_tools.vehicle_io` (not bundled). `-ExporterRoot` points to the Python module root.
- Your own authorized installed game 1.069.0 and upstream Workshop dependency 3837084006.
- An effective local package containing the ordinary core, optional V16 logistics, then [optional V18 logistics](../logistics-v18/README.md). V19 is not automatically executed by the core build.
- For the **Balkan workflow only**, an additional compatible, locally prepared Ford ambulance overlay must already be present. It must supply the exact native local model `ww1polish_fordt_ambulance`, both French Conquest/Skirmish purchase templates `squad_ww1polish_fordt_ambulance_16(fra)` and `squad_ww1polish_fordt_ambulance_18(fra)`, and its rendered asset aliases in the input `resource/interface.pak` (portrait_squad, unit_icon, unit_icon_small, four native states each). The existing Fiat 15 asset aliases must also remain present. The V18 Bulgarian Opel node `squad_ww1polish_opel_truck_con(bul)` is a required research anchor. The separate [V13 local ambulance source workflow](../ambulances-v13/README.md) provides the required upstream-local conversion and catalog source; its full portable model rebuild remains unverified. The core alone still does not satisfy this prerequisite. The generator deliberately stops if these prerequisites are missing.

## Prepare all three visual batches

Copy only the source files of this folder to a new local scratch directory. Never run these scripts in the source checkout: they extract authorized local donor files alongside their own source, then generate Blender, texture, model and render files. The preserved local originals are never modified. The German and Benz art folders use the same validated Berliet import runner as the UK batch, coupled to their own original model-create/check code.

From the isolated scratch directory:

```powershell
$mod = 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006'
$blender = 'X:\Blender\blender.exe'
$exporter = 'X:\gem2-toolkit'
foreach ($art in 'uk-art','german-art','benz-art') {
    & ".\$art\Build-LogisticsArt.ps1" -ModRoot $mod -BlenderPath $blender -ExporterRoot $exporter
}
```

Each separate art folder produces a validation report, final native game model folder(s) and front/rear/right renders. Inspect these before catalog generation. The original Benz procedural source was derived from the local V18 art source; the staged create/check files are the actual resulting source code, so it no longer requires copying an earlier generated Blender file from V18.

## Generate and merge local catalog overlays in order

Work only on a **copy** of your effective package containing prior overlays. Set variables in the scratch directory:

```powershell
$pkg = 'X:\local-core-plus-v18\package'
$icons = (Resolve-Path './Build-RenderedVehicleIcons.ps1').Path
```

**1. UK** (two IDs, four Skirmish entries):

```powershell
& ./Build-LogisticsUKV19.ps1 -ModRoot $mod -PackageRoot $pkg -ArtRoot './uk-art' -IconBuilder $icons -OutputRoot 'X:\v19-uk-output'
```

Validate the result, then merge `X:\v19-uk-output\patch` into a separate package copy (including its native UI files). Set `$pkg` to that effective copy.

**2. Germany** (one ID, three Skirmish entries):

```powershell
& ./Build-GermanLogisticsCatalogV19.ps1 -ModRoot $mod -PackageRoot $pkg -ArtRoot './german-art' -IconBuilder $icons -OutputRoot 'X:\v19-german-output'
```

Validate and merge the `patch` tree into another effective package copy. These UK and German steps do not need the Ford ambulance prerequisite.

**3. Balkans** (only if all Ford/Opel/Fiat prerequisites above exist). The first stage writes an overlay directly, not a nested `patch` directory. The Benz stage extends that same isolated output using the newly generated Fiat-family purchase as its catalog and research template:

```powershell
$sourceRes = Join-Path $mod 'resource'
$balkan = 'X:\v19-balkan-overlay'
& ./Build-BalkanLogisticsV19.ps1 -InputPackage $pkg -SourceResource $sourceRes -OutputOverlay $balkan
& ./Build-BalkanBenzV19.ps1 -InputPackage $pkg -SourceResource $sourceRes -ArtRoot './benz-art' -BalkanOverlay $balkan -IconBuilder $icons
```

Validate both `validation.json` and `benz-validation.json`. Only then merge the generated `resource` and `localizations` folders into another copy of the package. Existing local archive/card merge procedures must preserve all original entries; the Balkan generator reads the exact Ford and Fiat asset aliases from `resource/interface.pak`, not just loose files. Do not substitute unknown models or change prices or functionality just to force a build through.

Local development evidence: UK two Conquest/four Skirmish; Germany one Conquest/three Skirmish; Balkan four Conquest/eight Skirmish after Benz. All use ten locale catalogs, and native model reimport and donor-game behavior checks passed for the new visual variants. The copied portable sources are syntax-checked, but this staging operation does not repeat rendering or packaging and is not a game-runtime test.

## 4. France/Austria medical transport (completed source)

Two new original display-art variants: French Berliet CBA sanitary-support transport (1915+) and Austrian Puch 14/38 sanitary transport (1916+). The Puch uses the exact locally installed light Ford donor, not an asserted exact historical chassis replica. This batch adds no healing or resupply function. See [visual provenance](PROVENANCE.md).

The medical source folder expects two explicit authorized local scratch art roots: the completed V18 art workspace containing `berliet.blend` and `donors/berliet`, and the V13 Ford art workspace containing `fordt-source.blend` and `fordt-source`. These variables refer to locally generated/imported work files, not files included in this repository. Copy only `medical-art` source into a separate scratch folder before running:

```powershell
$env:WW1_GEM2_EXPORTER_ROOT = $exporter
$env:WW1_V18_ART_ROOT = 'X:\prior-v18-art-scratch'
$env:WW1_FORD_ART_ROOT = 'X:\prior-v13-ambulance-scratch'
foreach ($script in 'create.py','check.py','create-puch.py','check-puch.py') {
    & $blender -b --python (Join-Path 'X:\medical-art-scratch' $script) --python-exit-code 1
    if ($LASTEXITCODE -ne 0) { throw "Medical display-art step failed: $script" }
}
& ./Build-MedicalLogisticsV19Combined.ps1 -ModRoot $mod -PackageRoot $pkg -ArtRoot 'X:\medical-art-scratch' -IconBuilder $icons -OutputRoot 'X:\v19-medical-output'
```

Use the effective locally assembled package following prior optional overlays; the generator validates the existing French Berliet donor and Austrian research anchor, and the British Ford Model T transport from the core V14 catalog. `create.py/check.py` generate the Berliet and `create-puch.py/check-puch.py` generate Puch, including the verified suffixes `-front-final.png` and `-front-final-v2.png` used by the catalog builder. The `original.py` inspection/preview is optional and not necessary for build. Review both art validation outputs, then the catalog `validation.json`. Local development evidence confirms two Conquest entries, five Skirmish entries, ten locales and 48 native TGA states; final native reimport checks succeeded. Path parameter handling is portable source-only; the fresh Blender pipeline was not rerun here.