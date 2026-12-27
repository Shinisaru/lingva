# LingvaKit phonology handoff

For the delivered package through batch 18, start with the [user guide](../lingvakit/README.md), the [Project Manager handoff](project-manager-handoff.md), and the [grammar developer handoff](grammar-developer-handoff.md).

## Start here

Work as the project's Swift engineer. Read the [working agreement](../../AGENTS.md), [project status](status.md), and architecture decisions D2 and D3 in the [decision register](architecture.md#decision-register). Use the existing Lingva workspace so the Product Manager’s uncommitted source moves are visible.

The Product Manager approved the segmental inventory model in D2. Keep tests deferred until requested. Work stays within LingvaKit.

## Current code

- [Phone](../../LingvaKit/Models/Phonology/Realization/Phone.swift) stores an unbracketed transcription such as `pʰ`. Use `try Phone(validating: text)` for editor input. It applies the same checks as configuration loading. The existing `Phone("pʰ")` initializer requires known-valid text.
- [Phoneme](../../LingvaKit/Models/Phonology/Phoneme/Phoneme.swift) stores a local ID, one required consonant or vowel description, phonation, nasality and segmental quantity. A phoneme ID carries no spelling or pronunciation requirement.
- [Language](../../LingvaKit/Models/Language/Language.swift) owns a [Phonology](../../LingvaKit/Models/Phonology/Phonology.swift) containing its inventory and allophonic rules. [LanguageConfiguration](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift) uses the same model for single-language and multi-language files.
- [Syllable](../../LingvaKit/Models/Phonology/Syllable/Syllable.swift) represents one annotated occurrence. Use `validate(in:)` to check its phoneme IDs and constituent patterns against a particular language.

A `PhonemeClass` groups inventory members by a conjunction of `Phoneme.Test` values. A rule can target a class, select one as a neighbour, or both. `Phonology` retains authored class rules and individual rules, then expands them into effective rule sets. See the [version 5 example](swift-model-proposal.md#reusable-phoneme-classes-in-version-5) for class outputs and per-phoneme fallbacks.

Each [AllophonicRuleSet](../../LingvaKit/Models/Phonology/AllophonicRule/AllophonicRuleSet.swift) belongs to one target inventory ID. Its rules map an occurrence to a phone when all their conditions hold. Its optional elsewhere phone covers contexts where all those rules fail. Conditions cover phonological word edges, target constituent membership, onset-initial position, stress, and tests on the immediately preceding or following phoneme in the same onset, syllable or phonological word. The [configuration examples](swift-model-proposal.md#implemented-root-and-file-format) show the neighbour selector and its supported tests. `PhonologicalWord` is a typealias for `[Syllable]`. Pass a nonempty array to `realize(phonologicalWord:)` to establish the word boundaries. The results preserve syllable order and constituent positions. In an isolated syllable, whether its first segment starts the word or its last segment ends the word is unknown. A word-scoped neighbour beyond the syllable also has unknown context. Missing stress leaves a stress condition undecided unless another condition already rules out the match.

Version 6 stores `Language.phonologicalForms` alongside each variety’s phonology. Each form contains a nonempty word and a sparse map of syllable indices to lexical tone annotations. Build forms with `PhonologicalForm(id:syllables:syllableTones:)`, then pass them to the throwing `Language` initializer to check form IDs, phoneme references and declared tones. Read them through the existing language configuration loader. [Lexical tone format](swift-model-proposal.md#lexical-tone-in-version-6)

Version 7 stores complete pattern lists by syllable constituent on `Phonology.syllablePatterns`. Call `try phonology.validate(phonologicalWord: syllables)` to check a supplied parse. Embedded forms undergo the same placement checks during construction of the language and configuration loading. [Phonotactic validation](swift-model-proposal.md#phonotactic-validation-in-version-7)

Version 8 adds variety-specific weight, primary stress assignment on supplied parses, exact stress conditions, and independently addressable moras for lexical tone. Call `assigningStress(to:lexicalStress:)` to derive an annotated word and `moras(in:at:)` to inspect the bearers in one syllable. [Model and fixtures](swift-model-proposal.md#weight-stress-and-mora-tone-in-version-8)

Version 9 stores a variety’s syllabification preference. Use `syllabifications(of:)` to enumerate all analyses for a sequence of inventory IDs and `preferredSyllabifications(of:)` to apply the declared preference. [Syllabification contract](swift-model-proposal.md#syllabification-and-preference-in-version-9)

Version 10 adds exact inventory tests for the relative timing of oral closure, nasal airflow and glottal constriction. [Gesture timing contract](swift-model-proposal.md#consonant-gesture-timing-in-version-10)

Version 11 allows a target’s allophonic rules to set or copy features. Both realization overloads combine the changes, then transcribe the resulting segment. [Surface feature composition](swift-model-proposal.md#surface-feature-composition-in-version-11)

## Coverage and open work

Consonants support simultaneous primary places and secondary articulations. Vowels support an ordered trajectory of qualities. A segment-level quantity of `unmarked` leaves length unspecified. The [implementation roadmap](phonology-roadmap.md) tracks later batches. Version 16 adds variety-specific restrictions at onset–nucleus, nucleus–coda and within-word coda–onset junctures. [Model and fixtures](swift-model-proposal.md#cross-constituent-phonotactics-in-version-16)
