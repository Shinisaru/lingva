# Architecture and decisions

## Active structure

LingvaKit owns the Swift models, validation and versioned configuration format. The planned MCP adapter will let an agent apply questionnaire answers through the package. LingvaKit has no external package dependencies.

The standalone SwiftUI shell and Xcode project record the earlier macOS prototype. The Product Manager cancelled the app in D7. [SwiftUI shell](../../LingvaMac/LingvaApp.swift) · [Xcode project](../../Lingva.xcodeproj/project.pbxproj)

## Onboarding structure

- At onboarding, LingvaKit re-exported its local initialization and equality macros. The package and Xcode lockfiles then pinned SwiftSyntax 509.1.1 at `64889f0c732f210a935a0ad7cda38f77f876262d`.
- The retired app contained a SwiftUI starter view and a disconnected sample using an old phoneme initializer and macro names. Its iOS 17.6 project repeated the LingvaKit dependency, requested the obsolete macro product, and had an empty UI test target. The Aldisch umbrella header had no target.

## Source versus handover

| Area | Historical intent | Files at onboarding |
| --- | --- | --- |
| Phoneme and phone | The last explicit phoneme was a `Codable`, `Hashable` value with an IPA symbol and consonant/vowel features. A separate phone, inventory-scoped phoneme and contextual allophony were under discussion. | `Phoneme` is an ID-only class declaring macro-assisted equality. `Phone` is a value holding unrestricted symbol text with a stored bracketed ID. Articulation and vowel files are empty and contextual realization is absent. [Models](../../LingvaKit/Sources/LingvaKit/Models/Phoneme/Phoneme.swift) |
| Protocols | Proposed `StringIdentifiable`, `IPARepresentable`, `LngUnit`, `IPAUnit` and an `ipa` property. | Equivalent protocol names are present with `ipaString`. The ID default supplies phone transcription. `Phoneme` does not adopt `LngUnit` or `IPAUnit`. [Public declarations](../../LingvaKit/Sources/LingvaKit/LingvaKit.swift) |
| Orthography | Four word positions, forms with independent dialect/archaic/vulgar fields, reverse lookup with a private backing map and `at:` label. | The same mapping idea is implemented. Rules use `@memberWiseInit`, the backing map is public and immutable, and lookup uses `position:`. Orthography IDs have no inventory validation. [Orthography](../../LingvaKit/Sources/LingvaKit/Models/Orthography/) |
| Phonotactics and generation | Onset, nucleus, coda and stress discussion, including word-edge and cross-syllable restrictions. No accepted syllable implementation or Aldisch inventory. | `Syllable.swift` is commented out. Inventory, tokenization, syllabification, stress, phonotactic validation, generation/search, lexicon, morphology, syntax, semantics, and translation have no live implementation. [Syllable file](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Syllable.swift) |

The reverse index is the only implemented linguistic lookup algorithm. It traverses rules and forms, appends each phoneme ID under the spelling and position, and returns all matching IDs or an empty array. It accepts an already segmented spelling, including a multigraph. Candidate order follows input traversal, duplicates survive, and variant metadata does not carry into results. The spelling list has no specified order. Whole-word segmentation and forward spelling selection remain future work.

## Historical linguistic constraints

- The historical feature-bearing phoneme proposal used a symbol with consonant place and manner or vowel height and backness. That coarse split cannot distinguish rounding pairs such as [i] and [y]. It also leaves open how to model glides, syllabic consonants, diphthongs, complex segments and contrasts involving duration or phonation. Historical discussion considered rounding, voicing, phonation, length, nasality, glottalization and aspiration. Stress and tone generally belong to prosodic units. Expand the model where an approved language profile requires it.
- The historical design rejected descriptive strings such as `vowel(front,high)` as general identifiers. Phonemic notation `/t/`, phonetic notation `[tʰ]`, orthographic spelling, and software identity serve different purposes. A shared feature catalog and language-specific contextual realizations were proposals. Realizations may involve sequences, neighboring natural classes, boundaries, or stress. Free variation, dialect and register are possible extensions.
- Orthography keeps initial, medial, final and isolated positions distinct from syllable roles. Dialect, historical and register flags can overlap. The previously accepted lookup had no fallback position or forward spelling selection policy. The project owner preferred readable expanded dictionary mutation. Historical illustrative rules establish no Aldisch inventory or spelling policy.
- Phonotactics concerns phoneme sequences. Evaluate allowed onsets, nuclei, codas and syllable shapes as well as word-edge and cross-syllable restrictions. Onsets and codas can be empty, and a normally obligatory nucleus can be a syllabic consonant. Length limits are optional profile or generator constraints. Preserve structure in structured serialization if required. The historical proposal to encode onset, nucleus, coda and stress in a custom string was never accepted. Aldisch inventory, clusters, stress, and grammar are still unapproved.

## Decision register

| Record | Status | Decision / criteria |
| --- | --- | --- |
| D1 | App scope superseded by D7 | Keep the Swift package independent of clients. Add language-specific data separately when a profile is approved. |
| D2 | Inventory and first allophonic rules approved by the Product Manager | Each language owns a phonology with a nonempty phoneme dictionary and a dictionary of rule sets keyed by target phoneme ID. Each rule set contains one or more unordered rules and an optional elsewhere phone. An elsewhere phone applies when all ordinary rules for that target fail. Versions 3 and 4 mirror this structure. Version 5 stores named inventory classes as conjunctions of shared phoneme tests. It preserves authored phoneme rules, class rules with fixed or complete per-member outputs, and per-phoneme fallback phones. Realization combines all applicable rule sources for each inventory ID. Neighbour conditions can select an ID, a shared feature test or a named class. The required consonant aspiration field can explicitly express an unspecified inventory value starting in version 4. Loading earlier versions migrates inventories and rules. Each immutable phoneme has one required consonant or vowel payload and carries phonation, nasality, and segmental quantity. Phoneme equality and hashing use the ID. Comparing phonologies checks every inventory description and rule set. The Swift model defines the configuration schema. Unknown phoneme fields and ID-only records are errors. An annotated syllable stores ordered inventory references in its onset, nucleus and coda, with explicit stress. A rule selects one phone for a local phoneme under conditions on a syllable occurrence. A neighbour condition selects an immediately adjacent occurrence by direction and domain, then tests one phoneme property. Conditions on the same neighbour combine conjunctively. A phonological word is an ordered array of syllables. Passing it to word realization establishes both word boundaries. Supplying an isolated syllable leaves its surrounding word context unknown. Rule order carries no priority. With missing context, ambiguity reports the phones licensed in every compatible completion when there are at least two. A single realization or an unmapped result requires agreement across completions. Version 6 associates a declared lexical tone, or explicit tonelessness, with a syllable occurrence in an authored form. Omitted annotations represent unknown tone. Mora-level associations remain open. |
| D3 | Accepted 2026-12-16 | The Product Manager approved removing the custom macro exports and SwiftSyntax dependency. Use an explicit initializer with the same orthography rule arguments. The ID-based phoneme equality introduced in this change continues under D2. |
| D4 | Accepted 2026-12-16, macOS app superseded by D7 | The Product Manager approved retiring the iOS project and creating a native Mac app from scratch. |
| D5 | Accepted 2026-12-21 and subsequently clarified by the Product Manager | Build a Swift-native language description model with scoped units, relationships, and rules. Examples and source references are optional supporting information. The Product Manager removed the standalone Analysis concept from the core. One rule can have several wordings, but substantively distinct rules keep separate identities even when they fit the same example. Use external formats and data at the boundaries. [Core model](core-linguistic-model.md) · [Foundation review and test matrix](framework-design.md) |
| D6 | Accepted 2026-12-22 and subsequently clarified | One `Language` covers one variety and can record typed relations to other languages. Both `Language` and `LanguageFamily` have string IDs. A versioned JSON configuration contains one or more entries. Family names are configuration data, and families are derived from those names. [Root and file format](swift-model-proposal.md#implemented-root-and-file-format) |
| D7 | Approved by the Product Manager | Cancel the native macOS app. The user answers a predefined questionnaire and an agent authors the configuration through MCP. Keep validation and atomic persistence in LingvaKit so the adapter can report invalid answers and save a consistent language record. Embed phonological forms under each language so a new tone and a form referring to it can be saved together. Direct JSON editing is exceptional. |

When a decision is accepted, record date, Product Manager approval where needed, alternatives considered, rationale, and consequences in its record. Record supersession by reference.

## Framework design review

The approved [delivery order](roadmap.md) starts with general linguistic representation. The earlier author-supplied phonotactic profile and early word generator proposal was rejected. Existing sound and writing types are inputs to the review. The first contextual realization conditions are recorded in D2.

The [foundation review](framework-design.md) contains the earlier cross-domain proposal, desk-checked examples, acceptance fixtures, and adoption and Swift port assessment for D5. The current model and diagrams incorporate the later scope clarification.

The [core linguistic model](core-linguistic-model.md) specifies the conceptual entities and relationships. Its independent Chintang check led to a typed prosodic hosting relationship distinct from structural membership and sequence order.

The [foundation diagrams](foundation-diagrams.md) show those concepts as UML-style associations and trace the Chintang example at the instance level.

The [Swift model proposal](swift-model-proposal.md) records the first root and file-format slice. Its broader model sketch remains under review.
