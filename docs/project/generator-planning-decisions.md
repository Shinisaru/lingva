# Generator planning decisions

**Product direction recorded, 31 December 2026.** See the [approved requirements](requirements.md#approved-scope-from-the-project-owner) and [decision register](architecture.md#decision-register). The [Swift interface](generator-api-plan.md#smallest-shared-interface) and [development handoff](generator-implementation-roadmap.md#first-useful-delivery) remain proposals.

| Choice | Direction | Work affected |
| --- | --- | --- |
| 1 · Adjustable | Let the author move between Compact and Wider, with exact family and isolate counts available. | R88, D126 · G00–G02 |
| 2 · A | Preserve the saved result and offer an explicit upgrade on a copy. Exact reruns use matching algorithms and data. | R89, D127 · G00–G03 |
| 3 · B | Use ZIPFoundation for compressed `.lingva` packages. | R83, D128 · G00 and G03 |
| 4 · A | Include necessary ancestors. Leave extra extinct branches to the author by default. | R90, D129 · T01 |
| 5 · Revised | Each language file groups one language and its dialects. Allow links to other languages in the same package. | R5, R83 and R87, D130 · G03, K02–K05 and F06 |
| 6 · B | Support all mechanisms from the generation studies within approved scope by the first complete release. | R91, D131 · C01–V01 |
| 7 · A | Check all required coverage and demonstrate each required function through representative examples. | R92, D132 · F05 and V01 |

## Adjustable map size

The [calibration proposal](generator-calibration.md#interpolate-the-count) uses a per-source scale from 0 to 100. Compact at 0 is the proposed default. The midpoint averages four independent families or isolates, compared with three at Compact and five at Wider. The scale adjusts the distribution. Authors who need specific counts can enter them directly.

## Package and language boundaries

Illustrative layout for an author with two English dialects and a separate German language.

```text
world.lingva
├── generation.json
└── languages/
    ├── english.json
    └── german.json
```

The English file holds the finalized US and UK dialect records. Preserve each dialect’s identity, family placement, local grammar and vocabulary. There is no requirement for an invented standard English record. An English name may link to its conventional German counterpart in the same package. Use stable IDs for these links. Display names and aliases are editable labels.

A dialect under review stays in generation state. Keep its earlier accepted record if it has one. Finalizing another dialect updates the shared language file without publishing unrelated draft changes. A shared family change can affect several files, each listed once in the R87 preview.

**Storage detail to confirm before K02 and K05.** The package boundary is settled. The proposed design keeps reusable compound rules, author transcription, writing roles, local naming conventions and usage preferences with the relevant language. Resolve cross-language links when the corresponding files are present. The alternative keeps this information in a shared package record and requires the package to use it. Both approaches separate generation history and D96 editorial recommendations from accepted language descriptions. See the [capability audit](generator-capability-audit.md#decisions-and-sequencing).

## Release and target checks

The [full release scope](generator-implementation-roadmap.md#release-coverage) applies to what the engine supports. Each target has its own selected mechanisms. For example, an explicitly unavailable plural can be a valid paradigm entry. If speakers need to express “several children”, the generator must demonstrate a way to do that. Missing required evidence blocks finalization. A licensed optional alternative can be valid without a separate worked example. Every repair pass and finalization still require author review.
