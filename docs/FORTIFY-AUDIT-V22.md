# Community Patch V22 — fortify.set audit

Scope: read-only local package audit, no runtime test or engine modification.

The native game archive resource/interface/interface.pak contains action/fortify.set. TBOE Workshop 3837084006 contains interface/action/fortify.set. These entries are byte-identical:
- Bytes: 7701
- SHA-256: 8f7bd5529cdbfcd7035a1ded330d542dc7800e744d49d9ef379a23ee57067367
- Both have 16 concrete top-level macro invocation records with 16 explicitly named, case-fold-distinct names. Five Action templates are not separate concrete IDs; zero include directives were present.
- The immediate native and TBOE action-set namespaces each have 67 files; 64 common files byte-identical, one common file differs, two native-only and two TBOE-only paths. This is not a runtime engine-ID enumeration.
- Both the installed Community package and the exact V22 optimized candidate contain zero loose or packed action namespace paths, no fortify.set override. Community therefore does not add action registry definitions via this namespace.

The TBOE maintainer reports a 256-ID engine limit and overflow crashes. No primary developer documentation confirming the precise limit, allocation mechanism or registry scope was found in targeted public searches. The local count of concrete records in one file cannot be compared directly to a global runtime ID limit or prove room for additional actions. Do not treat 256 as an established capacity or attempt an engine-level patch.

Recommendation: leave upstream action files untouched. Do not add a competing action registry in Community Patch. If a user encounters a crash, collect the exact short error, game build and active mod order; compare a clean TBOE-only campaign against the same setup with Community Patch, and do not infer this particular limit without matching evidence.

Optional release guard (manual, source only, read-only):
    powershell -File scripts/Assert-NoActionOverrides.ps1 -Package "path/to/package"

It returns JSON and fails if any loose or packed action registry path is found. The guard deliberately does not enforce a speculative 256 limit. It does not open saves, modify files, or launch the game.
