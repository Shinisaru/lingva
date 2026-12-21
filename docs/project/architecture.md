# Architecture and decisions

## Active structure

[The native SwiftUI shell](../../LingvaMac/LingvaApp.swift) builds through the new [macOS Xcode project](../../Lingva.xcodeproj/project.pbxproj). It is standalone while the engine contract and package reuse are evaluated. The Product Manager approved replacing the legacy app and retaining package sources as reference. The shell provisionally matches the package’s macOS 14 minimum. LingvaKit has no external package dependencies.

## Onboarding structure

- At onboarding, LingvaKit re-exported its local initialization and equality macros. The package and Xcode lockfiles then pinned SwiftSyntax 509.1.1 at `64889f0c732f210a935a0ad7cda38f77f876262d`.
- The retired app contained a SwiftUI starter view and a disconnected sample using an old phoneme initializer and macro names. Its iOS 17.6 project repeated the LingvaKit dependency, requested the obsolete macro product, and had an empty UI test target. The Aldisch umbrella header had no target.

## Source versus handover

| Area | Historical intent | Files at onboarding |
| --- | --- | --- |
| Phoneme and phone | The last explicit phoneme was a `Codable`, `Hashable` value with an IPA symbol and consonant/vowel features. A separate phone, inventory-scoped phoneme and contextual allophony were under discussion. | `Phoneme` is an ID-only class declaring macro-assisted equality. `Phone` is a value holding unrestricted symbol text with a stored bracketed ID. Articulation and vowel files are empty and contextual realization is absent. [Models](../../LingvaKit/Sources/LingvaKit/Models/Phoneme/Phoneme.swift) |
| Protocols | Proposed `StringIdentifiable`, `IPARepresentable`, `LngUnit`, `IPAUnit` and an `ipa` property. | Equivalent protocol names are present with `ipaString`. The ID default supplies phone transcription. `Phoneme` does not adopt `LngUnit` or `IPAUnit`. [Public declarations](../../LingvaKit/Sources/LingvaKit/LingvaKit.swift) |
| Orthography | Four word positions, forms with independent dialect/archaic/vulgar fields, reverse lookup with a private backing map and `at:` label. | The same mapping idea is implemented. Rules use `@memberWiseInit`, the backing map is public and immutable, and lookup uses `position:`. Orthography IDs have no inventory validation. [Orthography](../../LingvaKit/Sources/LingvaKit/Models/Orthography/) |
| Phonotactics and generation | Onset, nucleus, coda and stress discussion, including word-edge and cross-syllable restrictions. No accepted syllable implementation or Aldisch inventory. | `Syllable.swift` is commented out. Inventory, tokenization, syllabification, stress, phonotactic validation, generation/search, lexicon, morphology, syntax, semantics, and translation have no live implementation. [Syllable file](../../LingvaKit/Sources/LingvaKit/Models/Phonotactics/Syllable.swift) |

The reverse index is the only implemented linguistic lookup algorithm. It traverses rules and forms, appends each phoneme ID under the spelling and position, and returns all matching IDs or an empty array. It accepts an already segmented spelling, including a multigraph. Candidate order follows input traversal, duplicates survive, and variant metadata does not carry into results. The spelling list has no specified order. Whole-word segmentation and forward spelling selection remain future work.

## Historical linguistic constraints

- The historical feature-bearing phoneme proposal used a symbol with consonant place and manner or vowel height and backness. That coarse split cannot distinguish rounding pairs such as [i] and [y]. It also leaves open how to model glides, syllabic consonants, diphthongs, complex segments and contrasts involving duration or phonation. Historical discussion considered rounding, voicing, phonation, length, nasality, glottalization and aspiration. Stress and tone generally belong to prosodic units. Expand the model where an approved language profile requires it.
- The historical design rejected descriptive strings such as `vowel(front,high)` as general identifiers. Phonemic notation `/t/`, phonetic notation `[tʰ]`, orthographic spelling, and software identity serve different purposes. A shared feature catalog and language-specific contextual realizations were proposals. Realizations may involve sequences, neighboring natural classes, boundaries, or stress. Free variation, dialect and register are possible extensions.
- Orthography keeps initial, medial, final and isolated positions distinct from syllable roles. Dialect, historical and register flags can overlap. The previously accepted lookup had no fallback position or forward spelling selection policy. The project owner preferred readable expanded dictionary mutation. Historical illustrative rules establish no Aldisch inventory or spelling policy.
- Phonotactics concerns phoneme sequences. Evaluate allowed onsets, nuclei, codas and syllable shapes as well as word-edge and cross-syllable restrictions. Onsets and codas can be empty, and a normally obligatory nucleus can be a syllabic consonant. Length limits are optional profile or generator constraints. Preserve structure in structured serialization if required. The historical proposal to encode onset, nucleus, coda and stress in a custom string was never accepted. Aldisch inventory, clusters, stress, and grammar are still unapproved.

## Decision register

| Record | Status | Decision / criteria |
| --- | --- | --- |
| D1 | Required by current brief and reflected in existing layout | Keep the Swift package independent of the app. Preserve the SwiftUI shell. Add language-specific data separately when a profile is approved. |
| D2 | Open | Define inventory-scoped contrast identity separately from displayed IPA, phone realizations, and spelling. Decide where contrastive features live, whether a shared IPA catalog is needed, and how contextual realization refers to left/right context and boundaries if needed. The same feature can be contrastive in one language and contextual in another. IPA can include combining marks or tie bars. IPA display alone cannot encode lossless syllable structure. |
| D3 | Accepted 2026-12-16 | The Product Manager approved removing the custom macro exports and SwiftSyntax dependency. Use an explicit initializer with the same orthography rule arguments and implement phoneme equality by comparing its sole stored property, the ID. This is the current software behavior while the linguistic identity model in D2 remains open. |
| D4 | Accepted 2026-12-16 | The Product Manager approved retiring the iOS project and creating a native Mac app from scratch. The shipping macOS support floor remains open. |

When a decision is accepted, record date, Product Manager approval where needed, alternatives considered, rationale, and consequences in its record. Record supersession by reference.

## Framework design review

The approved [delivery order](roadmap.md) starts with general linguistic representation. The earlier author-supplied phonotactic profile and early word generator proposal was rejected. Existing sound and writing types are inputs to the review. The inventory, identity, and transcription questions in D2 remain open within that broader review.

The design review will consider foundational representation across linguistic domains, including modality and form, morphological and syntactic structure, and their relationships to meaning and the lexicon. These are review topics. The boundaries of the first implementation and the theoretical commitments of the later grammar model are open. Compare proposed abstractions against attested cases with documented analyses before selecting public Swift types.

Keep linguistic descriptions and their data independent of the later operations that transform or generate languages. Where those operations need additional concepts, derive the requirements from examples of language inheritance and dialect variation during their design phase. Keep app configuration and presentation outside the framework.

The first design question is what a linguistic description needs to express. Review these proposed separations before defining Swift types.

| Design axis | Question to test against examples |
| --- | --- |
| Language-wide claims and observed forms | Can we distinguish a form in an example from a proposed unit or pattern in the language and from the analyst’s account of that example? |
| Form, structure, and interpretation | Can we represent relationships among these layers without identifying a linguistic unit with its written spelling, spoken realization, or meaning? |
| Cross-language categories and local categories | Can the framework describe categories specific to one language while supporting explicitly defined comparisons across languages? |
| Variants and competing analyses | Can it preserve variation, uncertainty, and more than one defensible analysis of the same data? Decide how much of this the initial implementation needs. |

Use the first coverage fixtures to show that observations and analyses can be represented faithfully and queried as intended. A fixture should state its source, phenomenon, expected representation, and what assumption it would catch. Grammar execution, dictionary compilation, transformations, and generation have their own acceptance tests in later milestones.
