# V28 — Decorative awning surface clearance

Scope: visual-only display prop. No gameplay, operational equipment, collision, animation, attachment, or functional model work. No game/editor launch, installation, or publishing. V27 is unchanged.

## Evidence and decision

The prior Blender render-profile QA detected eight same-facing near-coplanar overlapping triangle pairs. The eight were localized to two isolated painted awning-rail components (28 triangles each) meeting the khaki canvas. The intersections are partial; coincident exact triangles were not found. The small projected overlap ratios of the largest cloth triangles are 4.4–8.0%, with normal dot >0.99998 and maximum measured plane offset <0.0036 scene unit. The paint rails have geometrically identical mirrored attachment layouts. A small inward end-clearance adjustment was chosen over deleting either strip or fabric triangles.

## Candidate

`holt75_visual` is a private local copy of the V27 display-asset folder. Only the PLY changed. The 96 vertex-position X values belonging to the two rail components were moved inward at the end faces by 0.025 scene unit, preserving every index, UV, material, normal byte, texture, bounding header, model and definition. No other vertex moved; all edited vertices belong to their respective rail component only, with no unrelated shared faces. 240 file bytes differ, source hashes and all other files unchanged.

- Source PLY SHA-256: `ba7aa944c9596ebffb56ca216eec3945e68cd84b8b4f76e229e79d45c02e5c96`
- Candidate PLY SHA-256: `9b83c55ed844da94aa67a24ed273c555071fbd431ebf596e3503bd76a5612c1f`

Fresh Blender native reimport: 58,515 vertices, 30,552 polygons identical; maximum coordinate verification error 0; ground z=0. Render-profile mesh QA: PASS, no errors or skipped checks, eight overlapping pairs reduced to zero, no detached islands. Residual UV overlaps/zero-area UVs, 96 degenerate faces, 52 zero-length edges, and 51 opposite-facing contact pairs remain warnings; their intent and potential cleanup were not certified and they were preserved. No visual or engine-side acceptance is claimed.

Reproduction: `analyze-holt.py`, `connectivity.py`, `repair-awning-rails.py`, `overlap-analysis.json`, `connected-components.json`, `validation.json`. The repair script fails if the candidate already exists, rather than overwriting it. The V27 input is read-only throughout.
