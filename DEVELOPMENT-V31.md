# Development checkpoint — V29–V31 and V17 demonstration

27 December 2026. This is a source-only development log, not a released Workshop package. TBOE remains the required upstream mod. No upstream or third-party asset is included here.

## Decorative visual work
- V29: four logistics display models passed Blender render QA. The two revised static props had exactly 48 and 216 zero-area triangles removed; 214 newly unreferenced vertices were removed. All nonzero triangle attributes remained identical. No gameplay or performance benchmark is claimed.
- V30: 11 additional static display objects audited. All 89 referenced TGA files decoded; no missing material images. Five static objects were repositioned as whole objects to rest at z=0. Their model geometry, UVs, textures, materials and animations were not otherwise modified. All 15 display objects were rendered twice on CPU (30 views). Five passed strict render QA; ten still have automated surface/isolated-island warnings requiring visual editor review. The previous working package remains unchanged.
- V31: presentation only. The 30 existing images were not changed; a lighter gallery background improved measured median silhouette contrast from 1.33 to 6.49. No new in-game or editor test was run.

These visual candidates remain isolated, non-operational static decorative assets. No playability, technical accuracy of functional components, full historical fidelity, or engine stability is certified.

## Temporary Conquest & Skirmish demonstration
A local V17 core-only demonstration was rebuilt from local upstream files, excluding any new experimental model and animation files. The static validation found 30 Skirmish rosters, 46,646 interface archive entries and 5,958 distinct default localization contexts. The installed local copy contains 296 files; all unchanged files were hash-verified. No release or upstream asset redistribution has occurred.

Early playtest feedback: a crash occurs during Conquest faction selection before the affected faction can be identified. The application reported a native access violation; its cause is not yet established. Static checks found all 2,821 research unit nodes in the corresponding rosters, valid prerequisites, no graph cycles or overlapping positions, and exact referenced icon frames. These checks do not prove engine stability.

The Skirmish source comparison revealed 334 separately named existing unit variants were previously collapsed by family/year normalization. The next revision should retain each valid distinct ID rather than merge across years, while continuing to remove only genuine duplicate IDs. Conquest has no missing valid upstream roster IDs in the ten supported factions, based on the static comparison. A malformed original entry is excluded pending a valid dependency. No fix is claimed until the revised roster, localization, portraits and categories are verified.

Update: the project owner reports that an upstream maintainer has approved publication of the demonstrated Conquest & Skirmish patch. This is not a blanket license for newly developed vehicle assets. Publication has not occurred; the candidate needs the roster, selection and portrait corrections above. The work is an unofficial temporary AI-assisted community effort, not an official TBOE release.
