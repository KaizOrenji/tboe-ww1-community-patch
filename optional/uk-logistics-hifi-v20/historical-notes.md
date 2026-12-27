# British historical logistics exterior art pilot V20
Development-only source and generated local native game-art assets. Do not copy donor-derived generated content to a public repository without permission.

## Visual evidence
FWD: HURL University of Hawai'i archival collection VEH-8 includes an open-bench 1918 model image and documents the surviving disk-wheel form: https://www.soest.hawaii.edu/HURL/HURLarchive/maritime_tmp.php?category=VEH-8 ; direct open-cab photograph https://www.soest.hawaii.edu/HURL/HURLarchive/images/Artifact/VEH-8_015.jpg . The Australian War Memorial service-color provenance is useful but its own restored vehicle's cabin, load tray, and canvas are explicitly non-original: https://www.awm.gov.au/collection/C1093055 . The design therefore does not pretend the previous restored-canvas art was a period-accurate replica.
Peerless: actual c.1917 AWM photograph https://www.awm.gov.au/collection/C296905 and 1919 close view https://www.awm.gov.au/collection/E05410 ; surviving period chassis photograph supports the visual spoked-wheel treatment https://www.awm.gov.au/collection/H01965A . No exterior photograph pixels copied. No functional mechanisms reconstructed.
 
## Visual updates
FWD is a distinct uncovered cab-forward form, high bench, rounded close-set grille, staggered maker mark, disc wheel appearance, flat running board, wood plank load bed with surface painted rivet motifs. Peerless is a long rounded hood, separate raised cargo canopy with smoother fabric surface, projecting cab shade, finer grille surface and 12-spoke appearance.
Both have original deterministic 256px diffuse textures with material-specific grain and subtle surface grime and preserve the original donor's native body/wheel attachment points. Wheels are cosmetic replacement meshes inside the extents of the imported native wheel displays. No actual construction specs are represented. All shapes are fictional scene coordinates.

## Reproducible build
Run Build-LogisticsArt.ps1 with ModRoot (authorized installed WW1 mod), BlenderPath and ExporterRoot. It extracts the already-installed noncombat Berliet game donor, imports it, generates only new decorative meshes/textures, exports PLY/MTL and reimports the final native folder for validation/render. Output entity IDs remain ww1polish_fwd_type_b and ww1polish_peerless_lorry. New visual PLYs documented in validation, original MDL and all other nonvisual resource files byte-identical (DEF only model-name substitution). No new gameplay mechanics.
 
## Fidelity and compatibility caveats
These are source-referenced exterior game-art interpretations, not exact scans. Remaining compromises include donor wheelbase, native driver/passenger sockets, dimensions and collision, undecidable original paint/weathering from monochrome photographs, and unseen rear/underside. No native game launch or animation runtime test has occurred. Exposure in small tactical zoom is promising; manual in-game validation remains necessary before release.
