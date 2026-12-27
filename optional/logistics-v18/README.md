# Optional local logistics expansion V18 (source only)

> **EXPERIMENTAL / exact-only users:** This source workflow generates approximate local historical visual variants, not verified exact native model identities. It is not part of the default native-only core or strict V19 configuration and is not recommended under the exact-only choice.

This separate workflow adds four noncombat game recruitment identities: Italian Pavesi-Tolotti Tipo A tractor, Serbian Packard Model E cargo truck, Ottoman Daimler cargo truck, and Bulgarian Opel cargo truck. The first three use newly generated visual interpretations with unchanged locally installed donor game behavior; Opel uses the existing exact installed model and a new faction catalog card only. The optional generator creates nine Skirmish entries and four Conquest research entries, using the original game data for registration. It is not executed by the automatic core build and does not install or publish anything.

## Requirements and order

- Windows, PowerShell 7.x and Blender 5.2.6 (local developer version).
- A separately obtained, compatible GEM2 GoH vehicle import/export toolkit providing `gem2_goh_tools.vehicle_io`, including `import_vehicle_folder` and `export_vehicle_folder`. The toolkit is not bundled. Set `-ExporterRoot` to its Python module root.
- Your own authorized installed game 1.069.0 and upstream Workshop dependency 3837084006.
- A completed core package **with the optional V16 logistics overlay already merged**. The Pavesi research prerequisite is the optional V16 Fiat 18 BL identity. See [V16 optional logistics workflow](../logistics-models/README.md). V18 is not a standalone add-on to a clean core without that prerequisite.
- A new isolated local scratch directory. Copy only the seven source scripts from this folder into it. The art builder extracts licensed local donor files alongside itself and generates Blender files, textures, models, renders and reports. Never execute it directly in the public source checkout, and never distribute those generated artifacts without appropriate permission.

## Build locally (no game installation)

1. Create a core+V16 optional package copy. Verify it contains `squad_ww1polish_fiat18bl_con(ita)` in the Italian Conquest catalog and research tree; leave the original core copy available for rollback.
2. In your new scratch folder, generate the V18 art from local installed donor files:

```powershell
pwsh -NoProfile -File ./Build-LogisticsArt.ps1 -ModRoot 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006' -BlenderPath 'X:\Blender\blender.exe' -ExporterRoot 'X:\gem2-toolkit'
```

This runs `inspect.py`, `create.py`, `check.py` and `render-opel.py`. Inspect `validation.json` and the four front renders. The three generated vehicle folders are `final/ww1polish_packard_e`, `final/ww1polish_ottoman_daimler` and `final/ww1polish_pavesi_tolotti_a`; the Opel render is `opel1912-front.png`, generated from the source model without editing it.

3. Generate the catalog overlay against the already assembled core+V16 package. Use a new output directory:

```powershell
pwsh -NoProfile -File ./Build-LogisticsCatalogV18.ps1 -ModRoot 'X:\SteamLibrary\steamapps\workshop\content\400750\3837084006' -PackageRoot 'X:\local-core-plus-v16\package' -ArtRoot . -IconBuilder './Build-RenderedVehicleIcons.ps1' -OutputRoot 'X:\separate-v18-output'
```

4. Read the resulting `validation.json` and inspect `patch/`. The overlay contains the three local model variants, their native UI artwork, and generated catalog/research/localization changes. The Opel is only a shared existing entity reference and native purchase icon. Merge the `patch` contents into a separate copy of the input package only after successful validation. Preserve prerequisite overlay order and never overwrite your original game or upstream mod.

The local development run generated 4 Conquest entries, 9 Skirmish entries, 84 native TGA states, seven icon identities, ten locales and three source-backed crew declarations. Research dependency/cost validation, unique positions, and native model reimport checks passed. The copied portable sources have been syntax-checked, but Blender rendering and packaging were not repeated as part of this source-only staging operation. Live game test remains pending; no claim of independently verified historical 3D dimensional accuracy.
