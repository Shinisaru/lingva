# Using LingvaKit

LingvaKit describes one spoken-language variety at a time. Supply the variety’s sound inventory, word and clause structure, selected readings, and any links to writing. Use the Swift models to validate and save the description and to compute pronunciations for supplied forms and phrases.

| What you want to do | Where to start |
| --- | --- |
| Open a saved example with two related varieties or two readings of one sentence | [Sample files](#open-a-saved-example) |
| Build a variety and pronounce a stored form | [Quick start](#quick-start) |
| Save languages, families, and variety relations | [Configuration files](#configuration-files) |
| Find legal syllabifications, assign stress and tone, or apply word rules | [Word phonology](word-phonology.md) |
| Apply phrasing, sandhi, intonation, or connected speech | [Phrase phonology](phrase-phonology.md) |
| Describe words, clauses, and selected grammatical readings | [Grammatical descriptions](grammar.md) |
| Follow a word to its base or its direct derivatives | [Derivations](derivations.md) |
| Use a whole word alongside analyzed words | [Whole-form coverage](whole-form-coverage.md) |
| Check grammatical features and possible forms without segmenting the word | [Whole-form queries](whole-form-queries.md) |
| Define required arguments and alternative word orders | [Phrase and clause patterns](construction-declarations.md) |
| Connect letters to sounds or mark a silent letter | [Direct spelling alignment](spelling-alignment.md) |
| Save and reopen paradigms, irregular forms and derivation links | [Saved morphology](saved-morphology.md) |
| Use whole words in clauses and spelling links | [Whole forms in readings](whole-form-readings.md) |
| Check a supplied sentence against a pattern | [Construction checks](construction-checks.md) |
| Check spelling variants and exceptions in context | [Spelling conventions](spelling-conventions.md) |
| Save and reopen *she went* without segmenting *went* | [Saved whole-form readings](saved-whole-forms.md) |
| Check word order and agreement separately | [Mixed readings and agreement](mixed-agreement.md) |
| Link *gave* and *up* across the object in *gave it up* | [Multiword expressions](multiword-expressions.md) |
| Check the spelling of *read* against a selected grammatical use | [Spelling through readings](reading-spelling.md) |
| Save alternative interpretations of one sentence | [Saved sentence patterns](saved-constructions.md) |
| Use an unsegmented word in *gave it up* | [Mixed expression uses](mixed-expressions.md) |
| Follow an event to its predicate sense and participants | [Event meaning](event-meaning.md) |
| Find entries by ID, spelling or spoken sequence | [Dictionary lookup](dictionary-lookup.md) |
| Save spelling rules, exceptions and alignments | [Saved spelling](saved-spelling.md) |
| Follow an event when a word has no internal analysis | [Mixed event meaning](mixed-events.md) |
| Distinguish a prohibition from the absence of an obligation | [Negation and obligation](meaning-scope.md) |
| Check register and politeness toward different participants | [Register and politeness](register-politeness.md) |
| Save the meaning of *gave it up* with each interpretation | [Saved expression and event meanings](saved-meanings.md) |
| Check negation and obligation with whole words | [Mixed scope](mixed-scope.md) |
| Compare a question and a request with the same wording | [Primary speech acts](speech-acts.md) |
| Find alignments and exceptions through dictionary lookup | [Dictionary spelling evidence](dictionary-spelling.md) |
| Save scope and primary speech acts | [Saved scope and speech acts](saved-scope-and-acts.md) |
| Check one usage condition across entries and forms | [Shared usage restrictions](shared-usage-restrictions.md) |
| Trace family membership through multiple parents | [Family hierarchy](family-hierarchy.md) |
| Inspect expression declarations and recorded uses | [Dictionary expressions](dictionary-expressions.md) |
| Save rules and example context for usage checks | [Saved usage restrictions](saved-usage.md) |
| Reopen and revise an example across two varieties | [Integrated example](integrated-usage.md) |
| Split and recombine a family hierarchy | [Family splits](family-splits.md) |
| Inspect restrictions linked to entries and forms | [Dictionary usage links](dictionary-usage.md) |
| Save ancestry with a language configuration | [Saved family hierarchies](saved-families.md) |
| Revise and recheck saved usage in two varieties | [Integrated saved usage](integrated-saved-usage.md) |
| Find saved restrictions through ordinary dictionary queries | [Saved dictionary usage](saved-dictionary-usage.md) |
| Review implemented boundaries and project priorities | [Project Manager handoff](../project/project-manager-handoff.md) |

## Run the examples

Use the Swift 6.4 toolchain and a macOS environment that meets the package’s deployment minimum of macOS 14. Run these commands from the repository root.

```sh
swift build
module_dir="$(swift build --show-bin-path)"
mkdir -p .build/guide-examples

example=QuickStart
swiftc -swift-version 6 -parse-as-library \
  -I "$module_dir" -L "$module_dir" -lLingvaKit \
  "docs/lingvakit/examples/$example.swift" -o ".build/guide-examples/$example"
".build/guide-examples/$example"
```

Set `example` to `WordPhonology`, `PhrasePhonology`, `AnalyzedPhrase`, `GrammaticalReading`, `GrammarConfiguration`, `CatalogUsage`, `FeatureChecks`, `SavedFeatureRules`, `ParadigmCells`, `RealizationRules`, `RealizationExceptions`, `Derivations`, `WholeFormCoverage`, `WholeFormQueries`, `ConstructionDeclarations`, `SpellingAlignment`, `SavedMorphology`, `WholeFormReadings`, `ConstructionChecks`, `SpellingConventions`, `SavedWholeForms`, `MixedAgreement`, `MultiwordExpressions`, `ReadingSpelling`, `SavedConstructions`, `MixedExpressions`, `EventMeaning`, `DictionaryLookup`, `SavedSpelling`, `MixedEvents`, `MeaningScope`, `RegisterPoliteness`, `SavedMeanings`, `MixedScope`, `SpeechActs`, `DictionarySpelling`, `SavedScopeAndActs`, `SharedUsageRestrictions`, `FamilyHierarchy`, `DictionaryExpressions`, `SavedUsage`, `IntegratedUsage`, `FamilySplits`, `DictionaryUsage`, `SavedFamilies`, `IntegratedSavedUsage` or `SavedDictionaryUsage` to run a different example. Each is a standalone Swift program that imports the public library.

In another Swift package, add LingvaKit as a package dependency and include its `LingvaKit` library product in the consuming target. For a local checkout, for example, add `.package(name: "LingvaKit", path: "../lingva")` to your package dependencies and `.product(name: "LingvaKit", package: "LingvaKit")` to the target’s dependencies. Then `import LingvaKit`.

## Open a saved example

Download or open either sample directly from this checkout. Both files contain deliberately small descriptions. The sound IDs and segment positions illustrate the links among records.

- [English varieties](samples/english-varieties.json) contains two varieties with the same alias, *English*. Each has its own entry for GIVE. One has the expression *give up* in *Could you give it up?* and three interpretations. The [revision example](integrated-saved-usage.md) changes the last interpretation from unspecified intent to a request. This file shows the result after that edit, with family ancestry attached.
- [Basque readings](samples/basque-readings.json) contains one spelling and two analyses. Subject and object change places between readings. The nouns have whole-form coverage. The [independent check](../project/toolkit-review/Acceptance.swift) exercises both readings with varying amounts of internal word structure.

From the repository root, use the public loader to read the English collection. Keep the configuration when saving so that its ancestry survives.

```swift
import Foundation
import LingvaKit

let url = URL(fileURLWithPath: "docs/lingvakit/samples/english-varieties.json")
let collection = try LanguageConfiguration.load(from: url)
collection.entries.forEach { entry in
    let uses = entry.description?.clauseReadings.count ?? 0
    print(entry.language.id, entry.language.alias ?? "", uses)
}
```

The two lines should read `en-us-i01 English 3` and `en-gb-i01 English 1`. Switch the path to `docs/lingvakit/samples/basque-readings.json` for one variety with two interpretations. To regenerate both samples, split and reassemble the collection, and compare the files byte for byte, run the [acceptance replay](../project/toolkit-review/report.md#replay-the-three-findings). It writes to a new directory under `.build` and leaves these samples untouched.

## Quick start

[QuickStart.swift](examples/QuickStart.swift) uses an English aspiration example. In the example, `p` is the ID of one **phoneme**. The phones `pʰ` and `p` are possible phonetic realizations of that phoneme. In prose, write the phoneme as /p/ and its phones as [pʰ] or [p]. In Swift, use `Phone("pʰ")` for the aspirated phone.

Inventory IDs are local to a variety and can be opaque strings. The example uses familiar phonemic symbols for readability. Each inventory key must equal its value’s `Phoneme.id`. A `Phoneme` compares and hashes by ID. Comparison of two `Phonology` or `Language` values also detects edits to inventory features.

The inventory contains two kinds of segments.

| Kind | Description |
| --- | --- |
| `Phoneme.Kind.consonant(Consonant)` | Manner, primary place or simultaneous primary places, secondary articulations, airstream mechanism, aspiration, and relative gesture timing where supplied. Use `.unspecified` for the aspiration value when the description leaves it to context. |
| `Phoneme.Kind.vowel(Vowel)` | An initial quality with height, backness, lip rounding, and tongue-root position. Add subsequent qualities in articulation order for a vowel with a trajectory. |

Both kinds carry phonation, nasality, and segmental quantity on `Phoneme`. Tone and stress have their own units and annotations. For phone text from a caller, use `try Phone(validating: text)`. The validator checks for empty text, whitespace, and transcription delimiters. Use `Phone(_:)` only with a string that satisfies those requirements.

After defining an inventory, create a rule and two annotated syllables. `p` is the same inventory member in both syllables.

```swift
let aspiration = AllophonicRule(
    conditions: [.firstInOnset, .inStressedSyllable],
    output: Phone("pʰ")
)
let pRules = try AllophonicRuleSet(elsewhere: Phone("p"), rules: [aspiration])
let phonology = try Phonology(allophonicRules: ["p": pRules], phonemes: inventoryByID)

let pin = try Syllable(coda: ["n"], nucleus: ["ɪ"], onset: ["p"], stress: .primary)
let spin = try Syllable(coda: ["n"], nucleus: ["ɪ"], onset: ["s", "p"], stress: .primary)
let first = try phonology.realize(phonologicalWord: [pin])
let second = try phonology.realize(phonologicalWord: [spin])
// first[0].onset  == [.realized(Phone("pʰ"))]
// second[0].onset == [.unmapped, .realized(Phone("p"))]
```

The arrays in `Syllable` contain **occurrences** of inventory IDs. Order and repeated IDs matter. The nucleus has at least one member and can include a consonant. Either margin may be empty. Stress is required and can be primary, secondary, unstressed, or unannotated. `PhonologicalWord` is an alias for an array of syllables. Pass a nonempty array when the input is a complete word. Use `Syllable.validate(in:)` to check a fragment and `Phonology.validate(phonologicalWord:)` when the word boundaries are known.

The example supplies a phone rule only for /p/. An `.unmapped` result for /s/ means the engine has no applicable realization for that occurrence. To realize the rest of the word, supply the remaining phone mappings. See the [word guide](word-phonology.md) for missing context, declared variants, conflicting rules, and complete-word requirements.

Save a reusable analysis by creating a `PhonologicalForm` and embedding it in the language. The language validates the form against the owning variety. Other records can reference the form by its stable, language-local ID. A form can also carry lexical tone and occurrence-specific phone exceptions.

```swift
let form = try PhonologicalForm(id: "pin", syllables: [pin])
let language = try Language(
    id: "example-english",
    name: "English aspiration example",
    phonologicalForms: [form.id: form],
    phonology: phonology
)
let phones = try language.realize(formID: form.id)
let trace = try language.trace(formID: form.id)
```

Ask for a trace when you need prosody or correspondence with the input. For several words with cross-word context, make a `PhonologicalPhrase` and use the [phrase APIs](phrase-phonology.md).

## Describe writing alongside speech

`WritingSystem` describes authored units and spellings. A spelling keeps its supplied text and can list unit IDs in logical order. A unit can be a letter, a mark, or a sequence such as a multigraph. Repeated IDs mark distinct positions within a spelling. Display direction is recorded separately from order. Text comparison uses Swift's canonical Unicode equality and preserves distinctions such as present and absent vowel marks.

`WritingDescription` validates the systems for a variety. A spelling can remain unlinked, or it can have any number of authored links to spoken form sequences or prepared grammatical readings. Each link keeps its targets together. If it supplies both targets, the spoken sequence must match the one in the selected reading. Registered grammatical readings can combine detailed spans and [whole-form coverage](whole-form-coverage.md).

`spellings(matching:in:)` and `links(for:in:)` retrieve the supplied records. `links(toReadingID:)` and `links(toSpokenForms:)` retrieve authored correspondences in the other direction. The Arabic fixture associates unvowelled `كتب` with three readings and associates each vowelled spelling with one reading. [Béland and Mimouni, Table 1](https://eoa.umontreal.ca/wp-content/uploads/sites/32/publicationsBelandR_dyslexiaArabicMimouni.pdf#page=7)

To explain which written positions represent a sound, supply a [spelling alignment](spelling-alignment.md) for a direct speech link. In *knee*, mark the first letter silent and group the last two positions together. Use [spelling conventions](spelling-conventions.md) to check a correspondence in an explicit grammatical context. For a link to a grammatical reading, [select the word occurrence](reading-spelling.md) to check alignment and conventions using its own grammatical evidence. Save the spelling and its link with the variety using a `LanguageDescription`. Automatic segmentation, choosing a reading or spelling, and bidirectional display belong to later work.

## Configuration files

Use `Language.save(to:)` and `Language.load(from:)` when you only need one variety's phonological model and its relation links. Use `LanguageConfiguration` to retain the complete entries, including authored descriptions and family labels. Its `families` view groups entries by the exact nonempty label. `LanguageFamily` contains the derived family ID and its member languages.

To trace ancestry, associate each populated label with a stable family ID in a [family hierarchy](family-hierarchy.md). Families can have editable names and multiple parents. A shared ancestor reached along two paths appears once. To [save ancestry](saved-families.md), call `withFamilyHierarchy(families:legacyGroups:)` on the configuration and save its return value. Use the reopened configuration’s `familyHierarchy` to [split and recombine selections](family-splits.md). A configuration containing only flat labels has no attached hierarchy.

```swift
let related = Language(
    id: "related-variety",
    name: "Related example variety",
    phonology: phonology,
    relations: [.init(kind: .dialectOf, targetLanguageID: language.id)]
)
let configuration = try LanguageConfiguration(entries: [
    .init(language: language, familyName: "Example family"),
    .init(language: related, familyName: "Example family")
])
try configuration.save(to: url)
let reopened = try LanguageConfiguration.load(from: url)
let memberIDs = reopened.families.first?.members.map(\.id)
```

`LanguageRelation` stores a `.dialectOf` or `.descendsFrom` link to a language ID. The target can be external to the file. The link is metadata. Provide each variety’s phonology explicitly. When changing a saved configuration, round-trip it through `LanguageConfiguration` to retain the entry metadata, even if it contains only one language.

The configuration loader understands schema versions 1 through 33. The root `schemaVersion` must use integer notation. For example, the loader accepts `33` and rejects `33.0` and `33e0`. The saver writes an integer version, the file kind and the data. The loader also checks discrete positions and counts before rounding can change them. For example, a detailed span’s word index can be written as `1`, `1.0` or `1e0`. A fractional index is invalid even when it would round to an integer. A description requires version 24 or later. Named feature rules and catalog usage require at least version 25. A flat collection uses the highest minimum required by its entries. An attached hierarchy requires version 33 even for a single variety. Files use sorted JSON keys and atomic replacement.

[Saved morphology](saved-morphology.md) requires version 26 for [paradigms and selected cells](grammar.md#link-inflection-cells-to-forms), [realization rules](grammar.md#check-how-a-grammatical-value-is-expressed), [realization exceptions](grammar.md#check-additional-and-replacement-forms) or [derivation links](derivations.md). A reader limited to version 25 will reject these files.

[Saved whole-form coverage](saved-whole-forms.md) requires version 27. Register each claim on its prepared reading and reuse it for every clause and spelling link that selects that reading. Omitting whole-form claims avoids raising the minimum to 27 for coverage.

[Saved sentence patterns](saved-constructions.md) require version 28. Each variety declares reusable patterns. Each clause interpretation keeps its own selections and assignments. Reopen the description to check order and agreement again or [look up the linked dictionary entries](dictionary-lookup.md).

[Saved spelling evidence](saved-spelling.md) requires version 29. Use `WritingDescription.withSpellingEvidence` to store conventions, their exceptions and alignments. A reading alignment identifies the word occurrence and uses the coverage already recorded for that reading.

[Saved meanings](saved-meanings.md) require version 30. Declare reusable expressions on the clause structure and attach each use and event predicate binding to the interpretation that selects it. Call `resolveSavedMeanings(in:language:)` on the reopened description to inspect the selected senses and participants.

Version 31 stores [scope and primary speech acts](saved-scope-and-acts.md) per interpretation. It also supports an optional descriptive `Language.alias`. Two varieties can both say *English* without affecting identification, lookup or family membership. Entries that omit all three fields keep their earlier minimum version.

Version 32 stores [shared usage restrictions](saved-usage.md), their links to entries and forms, and optional selections and context for individual word occurrences. Call `checkSavedUsage(in:language:)` on the reopened description to repeat the checks. [Ordinary dictionary queries](saved-dictionary-usage.md) include the saved links. An [explicit view](dictionary-usage.md) uses only its supplied definitions and links. The [two-variety workflow](integrated-saved-usage.md) demonstrates how to revise a saved rule and interpretation and preserve the last valid file after an invalid edit.

Version 33 stores the [family hierarchy](saved-families.md) once per configuration. A full save retains unused families and label associations. Exports carry every ancestor path for the selected varieties.

Treat the file as a serialized Swift model. The planned authoring workflow uses an agent and a predefined questionnaire over MCP. Today you can construct the model with Swift and use the loader to check existing files. The [schema history](../project/swift-model-proposal.md#implemented-root-and-file-format) is available when you need to inspect stored data or maintain a reader.

### Save an integrated description

Put each prepared reading in the entry's `readings` list. A clause reading and a writing description that use it must supply the same prepared reading. The stored file keeps one copy, and both refer to it by ID. A writing description can use a subset of the list. When you supply `clauses`, its word structure also supplies `words`.

```swift
let description = try LanguageDescription(
    language: language, clauses: clauseStructure, readings: preparedReadings,
    clauseReadings: clauseReadings, writing: writing
)
let entry = try LanguageConfiguration.Entry(language: language, description: description)
try LanguageConfiguration(entries: [entry]).save(to: url)
let restored = try LanguageConfiguration.load(from: url).entries.first?.description
```

Word structure, clause structure, and writing are optional. A writing-only description can link a spelling directly to speech or leave it unlinked. Reopening validates the supplied references, including unused lexical forms linked to speech and the morphemes named by grammatical phone rules when grammar is present. Use the reopened models to inspect agreement, project a reading into phonology, or look up authored spellings. [Version 24 file format](../project/swift-model-proposal.md#integrated-language-descriptions-in-version-24)

## Work with diagnostics

Validation failures throw. Configuration errors can supply the variety ID, the source path, and a reason. Array indices in that path count from zero. Keep the array of path components for field selection and use the localized description for display. Other typed errors cover invalid phone input, word or phrase lookup, phonotactic violations, prosody, and rule evaluation.

```swift
do {
    let configuration = try LanguageConfiguration.load(from: url)
    print(configuration.languages.map(\.name))
} catch let LanguageConfigurationError.invalidField(languageID, path, reason) {
    let variety = languageID ?? "(file)"
    print("\(variety) \(path.joined(separator: ".")) — \(reason)")
}
```

For authors building a valid phonology, `phonology.authoringDiagnostics` reports issues such as an unreachable rule or conflicting outputs in a licensed context. Surface alignment and the interpretation of uncertainty are described in the [word guide](word-phonology.md) and [phrase guide](phrase-phonology.md).
