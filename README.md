# LingvaKit

LingvaKit is a Swift library for describing spoken-language varieties and computing pronunciations from supplied phonological analyses. It can validate and syllabify phoneme sequences, apply word and phrase rules, and show how the resulting segments and prosody relate to the input.

- [Start here](docs/lingvakit/README.md) to build the package, run the Swift examples, and save or load a language configuration.
- [Word phonology](docs/lingvakit/word-phonology.md) covers inventories, rule evaluation, phonotactics, stress, tone, and word traces.
- [Phrase phonology](docs/lingvakit/phrase-phonology.md) covers phrasing, cross-word rules, tone derivation, connected speech, and phrase traces.
- [Project Manager handoff](docs/project/project-manager-handoff.md) and [grammar developer handoff](docs/project/grammar-developer-handoff.md) describe the delivered scope and the interface for the next milestone.

The package uses Swift tools 6.4 in Swift 6 language mode and declares macOS 14 as its deployment minimum. It has no external package dependencies. Run `swift build` from the repository root.
