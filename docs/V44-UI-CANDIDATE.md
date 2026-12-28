# Community Patch V44 - candidate UI review (source-only status)

Unofficial work for Call to Arms - Gates of Hell: Ostfront and required Workshop mod The Total Battle of Empires Beta Test (3837084006). Credits to the upstream developers; this is AI-assisted independent community work, not an official release or endorsement. The Community candidate concerns display and localization only; extra vehicle models belong to a separate future expansion and are not represented as delivered here. Existing source-only build scripts in the main repository describe historical experiments and do not produce or attest this V44 candidate.

## What was measured
- V40 localization review: 431 files, 9 localization files changed, 422 unchanged, 10,881 text-prefix formatting differences corrected. The static check found no conflicting localization contexts or placeholder mismatch in the examined baseline. This is not a claim that every translation was played or proofread; locale switching/graphical checks were limited to tested scenarios.
- V41: 434 files; three additional UI definitions only. The standalone loading legend avoids the coalition checkerboard and uses country flags with explicit labels; it is a separate legend rather than a claim that the engine's original dynamic avatar binding was replaced. Earlier loose icon override V42 and root archive override V43 did not replace the target HUD crests in their runtime test.
- V44 candidate: 434 files verified independently; 433 files match V41 exactly and one existing interface archive is different. Static comparison shows the original 49,988 archive entries and their raw records are unchanged; 10 narrowly scoped faction-avatar PNG entries were added. Ten independently reconstructed candidate canvases matched their decoded pixels. The small flags are resized from installed TBOE reference imagery, not newly generated detail; no HD claim, historical certification from a historian or independent asset ownership is implied.
- Local runtime inspection reported readable, historically themed flags and text labels in tested 8v8 and 2v2 scenarios. Full battle, two-client cooperative synchronization, save/reload and performance gains remain unverified. None of the candidate's payload is published with this status note. V40 remains the installed rollback reference.

## Evidence receipts (SHA-256)
Only checksums of local audit receipts are recorded, not those documents' upstream art, source files, generated assets or output. The receipts do not certify redistribution rights.

| Local evidence | SHA-256 |
|---|---|
| V44 candidate package manifest | `0c9fcd4f8e6ecee2ebed303afe7f8044cb1f09813e9afdec7c54d50e5a61dfce` |
| V44 avatar provenance | `6d47afd5bb631760ba8f4ddcd8f109e0ba0f4cb48374b01f79ae64ea9b5ca56f` |
| V44 independent static checkpoint | `8f447a812a41bc14743bfafbbA560ce44624216b9841e0ab1320fb2c244ca1bd` |
| V40 localization static verification | `05a15b4d13895b8c6abf30ea6573a8e2ab593aeF7fa8a25525ab992d67c72325` |

## Release boundary
Documentation only. No package, PNG, portrait, localization payload, game files, Workshop-derived content or archive is included or distributed; no alternative delivery or asset downloader is provided. Preserve the author's appropriate credits and required dependency. Private Workshop publication was requested but remains pending the merchant's legal/publication gate and necessary checks. Do not treat this note as proof of approval, deployment, full compatibility, or as an installation guide. This is not a vehicle expansion release.
