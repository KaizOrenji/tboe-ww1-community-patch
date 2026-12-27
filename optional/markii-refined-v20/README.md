# Optional refined Mark II historical visual recreation V20 (source only)

This is an experimental **historical visual recreation**, not an exact native Mark II model, an exact dimensional reconstruction, or a new mechanical/gameplay implementation. It uses the installed game's native Mark I female donor and preserves that donor's existing gameplay, animation, collision files and game entity data. The visual model declaration differs only by six audited display-reference removals, and one existing native diffuse texture gets newly drawn historical lettering. It does not replace the strict native-only configuration and is not included in the automatic core. No donor assets or generated model/texture/render data are distributed here.

## Historical visual references

- Bournemouth University, restoration work: https://www.bournemouth.ac.uk/news/2014-10-29/bu-academics-work-wwi-tank-restoration
- National Army Museum: https://collection.nam.ac.uk/detail.php?acc=1995-03-84-23
- Mark II female museum exterior reference: https://commons.wikimedia.org/wiki/File:Mark_II_tank_(female)_at_the_Tank_Museum,_Bovington;_front_view.jpg

The F53 / THE FLYING SCOTSMAN side lettering and 285 front marking are originally drawn glyphs inspired by documented historical appearance, not embedded photographs or copied photo pixels. This is a visual approximation of the exterior and historical markings, not an assertion of exact historic mechanical or equipment details.

## Requirements and order

- Windows, PowerShell 7.x, Blender 5.2.6, separately acquired compatible GEM2 GoH vehicle import/export toolkit providing `gem2_goh_tools.vehicle_io` (not bundled), and Microsoft DirectXTex `texconv` utility with PNG and BC1_UNORM/DXT1 support (not bundled).
- Your own authorized installed game 1.069.0 plus Workshop dependency 3837084006.
- A completed native-only core with the optional [strict Mark IV cosmetic skin](../markiv-native-skin-v19/README.md) already merged, as the tested local V20 candidate extends that configuration. Work on a private copy and leave strict installed configuration unchanged as fallback.
- Copy the five source scripts here into a new private scratch directory. The art builder extracts the local donor in the scratch workspace, converts and paints a diffuse texture, writes generated native file copies and preview renders beside itself. Do not execute it within the source checkout or distribute these generated outputs without appropriate permission.

## Local art generation (not a game launch)

```powershell
$modRes = 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006\resource'
& ./Build-RefinedMarkIIArt.ps1 -ModResource $modRes `
    -TexconvPath 'X:\DirectXTex\texconv.exe' `
    -BlenderPath 'X:\Blender\blender.exe' `
    -ExporterRoot 'X:\gem2-toolkit'
```

This recreates the source-backed native `mark_i_female` display variant `native-refined` and checks 118 original native dependencies against their local donor. Exactly six display references are removed and one diffuse texture is repainted. Native texture dimensions, DXT1 format and 12-mip layout remain unchanged. The native definition is identical except for the local identity's model filename. Inspect four generated front/side/rear/three-quarter artistic renders and validation output.

```powershell
& ./Build-MarkIIRefinedCatalogV20.ps1 `
    -PackageRoot 'X:\strict-native-core-copy\package' `
    -ModResource $modRes `
    -VisualRoot './native-refined' `
    -RenderPath './markii-refined-threequarter.png' `
    -IconBuilder './Build-RenderedVehicleIcons.ps1' `
    -Output 'X:\markii-v20-private-overlay'
```

The catalog generator checks the original local dependencies, then produces an isolated `patch` folder for one British middle-era Skirmish purchase, one Conquest research node (tested position 11,51 after the existing Mark I female node), ten locale catalogs and native icon states. Every existing game purchase/research entry and gameplay value is preserved. The new ID uses original Mark I gameplay. Merge this overlay into **another private copy** only after successful validation; never overwrite the strict package or original files. Keep any local generated assets private unless appropriate permission has been obtained.

## Test evidence and limitations

The locally developed V20 candidate was assembled and statically validated: 118 native dependencies remained byte-identical, only six display references removed, one diffuse retained the original 2048×2048 DXT1 12-mip layout, native Mark I gameplay and registered game crew remained unchanged, and 12 native UI frames across three sizes were validated. The existing native-visual reimport and separate front, side, rear and three-quarter images succeeded. No game runtime test. The copied portable source scripts have been syntax checked; the fresh entire extraction/texture conversion/reimport/assembly wrapper was not executed in this staging operation. Do not describe this as an exact or strict native Mark II model.
