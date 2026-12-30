# LingvaKit Swift model proposal

The Product Manager approved proceeding one type at a time, starting with the root. The [implemented root and file format](#implemented-root-and-file-format) take precedence over the earlier sketch below. Units, relationships within a description, and rules will be reviewed separately. The [core linguistic model](core-linguistic-model.md) and [diagrams](foundation-diagrams.md) explain those concepts independently of Swift.

## Implemented root and file format

`Language` identifies one language variety by a string ID and has a display name. It records a list of directed relations such as `descendsFrom` and `dialectOf`. Relation targets are language IDs. For example, a `descendsFrom` relation to `older-variety` states that the enclosing variety descends from that target. The target may be loaded separately. Loading a configuration does not resolve its relation targets.

`LanguageConfiguration.Entry` stores a `Language` alongside its configured `familyName` and an optional [integrated description](#integrated-language-descriptions-in-version-24). `LanguageConfiguration.load(from:)` and `save(to:)` work with one or more entries. Use a UTF-8 JSON file with a version, a kind, and the model data. Use `"kind": "language"` with one object in `data`, or `"kind": "languages"` with a nonempty array. A save with one entry writes the object form.

Use the configuration methods to round-trip family names. `Language.load(from:)` returns just the language from a single-entry file, and `Language.save(to:)` writes a single language with no assigned family. Unsupported versions, unknown kinds, and trying to load a multi-language file as a single `Language` produce explicit errors. Saves use formatted JSON and an atomic replacement. IDs are part of the model data and independent of file names.

```json
{
  "schemaVersion": 4,
  "kind": "language",
  "data": {
    "id": "river-variety",
    "name": "River Variety",
    "familyName": "River Family",
    "phonology": {
      "allophonicRules": {},
      "phonemes": {
        "42": {
          "id": "42",
          "kind": {
            "consonant": {
              "manner": "stop",
              "primaryPlaces": ["bilabial"],
              "secondaryArticulations": [],
              "airstream": "pulmonicEgressive",
              "aspiration": "unspecified"
            }
          },
          "phonation": "voiceless",
          "nasality": "oral",
          "quantity": "unmarked"
        }
      }
    },
    "relations": [
      { "kind": "descendsFrom", "targetLanguageID": "older-variety" }
    ]
  }
}
```

Versions 3 and 4 require a `phonology` object on each language. Its `phonemes` dictionary uses local IDs as keys, and each record carries the matching `id`. Every language requires at least one phoneme. The `allophonicRules` dictionary maps any subset of these IDs to rule sets. Each set requires a nonempty `rules` array and may include an `elsewhere` phone. Omit the target entry when the phoneme has no rules.

For a rule output or elsewhere phone, `id` holds the transcription itself, such as `pʰ` or `k͡p`. Empty text, whitespace, square brackets and slashes are invalid. Errors in rule payloads identify the variety and the JSON path to the offending field.

Editors can inspect `language.phonology.authoringDiagnostics` after loading. It identifies incompatible constituent, edge and neighbour requirements. It also flags an elsewhere phone if ordinary rules, taken together, match every context allowed by the inventory and syllable model. For example, rules for onset, nucleus and coda exhaust the positions of a target. If the nucleus rule also requires stress, an unstressed nucleus can still reach elsewhere. Phone outputs have no bearing on coverage.

For an inventory with ID `42` representing /p/, the following `allophonicRules` dictionary gives [pʰ] at the start of a stressed onset and [p] elsewhere. Missing stress at the start of an onset leaves the result undetermined.

```json
{
  "42": {
    "elsewhere": { "id": "p" },
    "rules": [{
      "conditions": [{ "kind": "firstInOnset" }, { "kind": "inStressedSyllable" }],
      "output": { "id": "pʰ" }
    }]
  }
}
```

Loading version 2 groups the flat rule array by target ID, collapses exact copies, and leaves each group’s elsewhere phone absent. A rule with empty conditions still applies unconditionally. Version 3 rejects duplicate rules within a group and saves the set in a deterministic order. Loading version 1 converts its required nonempty inventory into a dictionary and starts with an empty rule dictionary. Saving selects the highest schema required by any language in the file. A feature-changing allophonic profile uses version 11. Consonant gesture timing, explicitly unspecified nasality or phonation, and predicates testing these additions use version 10. A maximal-onset syllabification preference uses version 9. Prosodic profiles, exact stress conditions and mora tone associations use version 8. Syllable patterns require version 7, syllable-level lexical tones or embedded forms require version 6, named phoneme classes or new feature tests require version 5, and unspecified aspiration requires version 4. Other configurations save as version 3.

Language IDs must be unique within a configuration. When a later entry repeats an earlier ID, the error points to the later entry’s `id`. Distinct varieties may share local phoneme and form IDs. The file loader checks for repeated JSON keys before migration in every supported version. A duplicate phoneme error identifies the owning variety and the inventory key, or the later record’s `id` in a v1 array.

The condition `{"kind":"inConstituent","constituent":"coda"}` matches a target occurrence anywhere in its syllable’s coda. The other accepted values are `nucleus` and `onset`.

The condition `{"kind":"atWordEdge","edge":"end"}` matches the last segment of a complete phonological word. Use `"start"` for its first segment. In a one-segment word both conditions hold.

For *spin*, a rule can check whether the immediately preceding phoneme in the onset has inventory ID `s`. The loader accepts the earlier spelling `{"kind":"immediatelyAfterInSameOnset","phonemeID":"s"}`. Saving writes the following condition.

```json
{
  "kind": "neighbour",
  "neighbour": { "direction": "previous", "domain": "sameOnset" },
  "matches": { "kind": "id", "value": "s" }
}
```

`direction` accepts `previous` or `next`. Both occurrences must lie in the selected domain. With `sameSyllable`, adjacency follows onset, nucleus, then coda. With `samePhonologicalWord`, it continues across adjacent syllables in the supplied word. Versions 3 and 4 support `id`, `consonantManner`, `consonantPrimaryPlace`, and `nasality`. For example, `{"kind":"consonantPrimaryPlace","value":"velar"}` matches a consonant whose `primaryPlaces` includes `velar`. Two conditions with the same selector test the same occurrence. For example, a following nasal stop must satisfy both `consonantManner` with value `stop` and `nasality` with value `nasal`.

In version 1, each language requires `id` and `name`. Omitted `familyName` and `relations` default to an empty string and empty list. Family membership comes from `familyName`. An extra `familyID` key, if present, is ignored and omitted when saving.

`configuration.families` groups entries with the same nonempty `familyName`. Each derived `LanguageFamily` uses that name as its ID and contains its member languages. A one-member family is valid. An empty name leaves a language unassigned. Names are compared as Swift strings, without trimming or case folding. Families are returned sorted by ID, and members retain their order from the configuration. This flat view remains available alongside the optional hierarchy in version 33.

## Reusable phoneme classes in version 5

Each phonology carries five required dictionaries. `phonemes` is the local inventory. `phonemeClasses` maps each local class ID to its definition. `phonemeRules` and `classRules` map their respective target IDs to nonempty arrays of unordered rules. `elsewherePhones` supplies fallbacks by phoneme ID. Use empty objects for collections with no entries.

A class contains every inventory phoneme that satisfies all its predicates. Authoring diagnostics identify class-rule targets with no members in the current inventory. An empty predicate set includes the whole inventory. A vowel test specifies the initial or final quality of its trajectory. Both positions select the same quality in a monophthong. Predicate comparisons use the inventory analysis, including explicit values such as unspecified aspiration.

For an inventory containing voiceless stops with IDs `p`, `t` and `k`, these four dictionaries accompany `phonemes` inside the phonology object.

```json
{
  "phonemeClasses": {
    "voicelessStops": {
      "id": "voicelessStops",
      "predicates": [{"kind":"consonantManner","value":"stop"},{"kind":"nasality","value":"oral"},{"kind":"phonation","value":"voiceless"}]
    }
  },
  "classRules": {
    "voicelessStops": [{
      "conditions": [{"kind":"firstInOnset"},{"kind":"inStressedSyllable"}],
      "output": {"byMember":{"p":{"id":"pʰ"},"t":{"id":"tʰ"},"k":{"id":"kʰ"}}}
    }]
  },
  "phonemeRules": {},
  "elsewherePhones": {"p":{"id":"p"},"t":{"id":"t"},"k":{"id":"k"}}
}
```

This rule gives [pʰ] in stressed *pin* and the fallback gives [p] in *spin*. A `byMember` table must cover exactly the current class members. Loading reports missing and extra IDs when an inventory or class definition changes. Use `{"fixed":{"id":"ŋ"}}` to give every member the same output. Matching individual and class rules contribute all of their outputs. Distinct outputs can therefore produce an ambiguity. The target's elsewhere phone applies when all its rules fail.

A neighbour condition can select a class with `"matches":{"kind":"memberOf","value":"voicelessStops"}` or test an inventory property directly with `"matches":{"kind":"feature","value":{"kind":"vowelHeight","value":"close","at":"initial"}}`. Individual rules and class rules use the same conditions and the same feature comparisons.

## Inventory treatment of aspiration

Every consonant requires an `aspiration` field. In schema version 4, authors can explicitly write `"unspecified"` when the inventory analysis leaves aspiration open.

```swift
// Inside Consonant
public enum Aspiration: String, Codable {
    case unspecified
    case unaspirated, preaspirated, postaspirated, preAndPostaspirated
}
```

An explicit value describes the phoneme in the variety's inventory analysis. `.unspecified` means the author deliberately assigns it no aspiration value at that level. Allophonic rules still select the phone for each occurrence. A rule set can supply a predictable pronunciation whether or not an inventory value is specified. The assertion alone establishes neither surface pronunciation nor a contrast between two phonemes.

| Acceptance example | Inventory analysis | Expected realization |
| --- | --- | --- |
| English *pin* and *spin* | One stop ID, with aspiration unspecified in this analysis | The stressed onset-initial rule selects [pʰ] in *pin*. The rule following /s/ selects [p] in *spin*. |
| Hindi [pɑl] ‘nurture’ and [pʰɑl] ‘knife blade’ | Two stop IDs, one unaspirated and one postaspirated | The two IDs retain distinct outputs in the same initial position before [ɑl]. |

Both fixtures use explicit inventory values and authored realization rules. Missing, null and unknown aspiration values fail to load. [English aspiration examples](https://cvru.ac.in/PDFDoc/IODE/study-materials/MA-ENG/Sem-1/1MAENG5%20LINGUISTICS%20%26%20PHONETICS.pdf#page=146) · [Hindi examples from the IPA Illustrations](https://www.phonetik.uni-muenchen.de/studium/skripten/languagedemos/Demos/hindi.html)

## Lexical tone in version 6

The variety declares its tone categories in `Phonology.toneIDs: Set<String>`. A category ID is local to the variety. The first fixture uses `H`, `M` and `L`. Another variety can declare `rising` as a contour category. A category ID alone makes no claim about phonetic timing.

An immutable `PhonologicalForm` carries a local form ID, a nonempty `PhonologicalWord`, and sparse syllable tone annotations. Each annotation selects a zero-based syllable index in that word and contains either a declared tone ID or an explicit toneless marking. The absence of an annotation at a valid index means unannotated. An invalid index is an error. Use `try form.tone(at: index)` to read `.specified(id)`, `.toneless`, or `nil` for a valid unannotated syllable.

For the Yoruba fixture, reuse a single syllable value with onset `["b"]` and nucleus `["i"]`. Save three forms associating syllable 0 with `H`, `M` and `L` respectively. A second check puts two copies of that syllable in one form and changes the tone at only one index. Keep explicit tonelessness, an unannotated occurrence, and the fixture's specified mid tone distinguishable through loading. These fixtures adopt a three-category description of the lexical contrasts. [Maddieson, *Tone*, §1](https://wals.info/chapter/13)

Store authored forms in `Language.phonologicalForms`, a dictionary keyed by local form ID. The enclosing language scopes both the form ID and its references. Its `Phonology` defines the tones and phonemes available to those forms. An agent can address a form by language ID and form ID across questionnaire sessions. If an answer introduces both a tone and a form that uses it, validate the resulting configuration and save both in the same atomic replacement. Report reference errors with the language, form and field path so the agent can identify which answer needs correction. [Configuration authoring requirement](requirements.md)

For Swift callers constructing a `Language`, handle an unknown segment through `invalidFormPlacement(formID:violation:)`. Its `PhonotacticError` gives the reason `.unknownPhoneme(id)`, syllable index, constituent, and position. Handle an undeclared tone through `unknownToneAtSyllable(formID:syllableIndex:id:)`. These replace the previous `unknownFormPhoneme` and `unknownFormTone` errors from that initializer. A file error points to the entry in the serialized annotation array and identifies the bearer syllable in its reason.

Language schema v6 requires `phonology.toneIDs` and `phonologicalForms` on each language at their respective levels. Use an empty array or dictionary when there are no entries. Versions 1–5 load with empty collections. Use the existing language configuration load and save entry points for both single-language files and collections. A file containing a form or a declared tone requires at least v6. Files using only earlier features can continue to save in their existing compatible format.

The following fragment shows the `phonologicalForms` field of a language record whose phonology declares `b`, `i` and the tone `M`.

```json
{
  "phonologicalForms": {
    "bi-2": {
      "id": "bi-2",
      "syllables": [
        { "onset": ["b"], "nucleus": ["i"], "coda": [], "stress": "unannotated" }
      ],
      "syllableTones": [
        { "syllableIndex": 0, "kind": "specified", "toneID": "M" }
      ]
    }
  }
}
```

Changing the annotation to `{"syllableIndex":0,"kind":"toneless"}` explicitly marks this occurrence as toneless. An empty `syllableTones` array leaves the occurrence unannotated. Reject a mismatched form key and ID, a repeated bearer index, an out-of-range index, or a reference outside the enclosing variety. For example, an undeclared tone in the single-language example has the path `/data/phonologicalForms/bi-2/syllableTones/0/toneID`.

In v6 the bearer is a syllable occurrence. Version 8 also supports individual moras. Hyman and Katamba’s Luganda analysis motivates that extension and distinguishes underlying tonelessness from surface pitch. [Hyman and Katamba, §2](https://linguistics.berkeley.edu/~hyman/papers/2010-hyman-katamba-luganda.pdf#page=2)

## Phonotactic validation in version 7

Each entry in `syllablePatterns` declares the complete set of allowed sequences for one constituent. A supplied constituent passes when one of the patterns matches its entire sequence of inventory members in order. An omitted constituent has no variety-specific placement restriction. Inventory membership and the nonempty-nucleus requirement apply in both cases.

The Swift type is `[Syllable.Constituent: Set<[Phoneme.Match]>]`. Slots and allophonic neighbour conditions share `Phoneme.Match`, which accepts an exact ID, named class, or feature test. `AllophonicRule.NeighbourMatch` is an alias. For example, a small teaching profile can describe its onsets as follows.

```swift
let patterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [
    .onset: [[], [.memberOf("C")], [.memberOf("C"), .id("w")]]
]
```

In this profile, onsetless syllables, single consonants and two-segment onsets ending in /w/ satisfy the onset constraint. Darai /bwak/ supplies the attested positive example. Changing only /w/ to a known /p/ in synthetic /bpak/ violates the pattern at onset index 1. The source documents /w/ as necessary in the second position. Licensing every first consonant before /w/ and licensing an empty onset are assumptions of the teaching profile. [Maddieson, *Syllable Structure*, §2](https://wals.info/chapter/12)

Dhakal describes both /w/ and /j/ in the second position of word-initial clusters. Both accounts exclude /bp/ in the example. Give the fixture its source and limit its claim to the tested contrast. [Dhakal, *The Darai Language*, §3.1.1](https://elibrary.tucl.edu.np/JQ99OgQIizUxyjI9nB0on9OyLkqsGIf4/api/core/bitstreams/377ce7b5-e2b3-4a13-97b7-13b3de36e595/content#page=79)

**Validation entry points.** Call `try phonology.validate(phonologicalWord: syllables)` to check a supplied parse. `Syllable.validate(in:)`, the throwing `Language` initializer and configuration loading for embedded forms apply the same check. Inventory references throughout the word are checked first. A phonotactic violation identifies the syllable, constituent and first position at which all alternatives fail. If the sequence ends before a required slot, report the constituent field and the missing position in the reason. A failure at an existing segment points to that element, for example `/data/phonologicalForms/example/syllables/0/onset/1`. Existing realization APIs continue to operate on supplied parses.

For an isolated syllable, a possible preceding segment must be able to end a licensed syllable, and a possible following segment must be able to begin one. A word boundary is also possible on either side. When deciding if ordinary rules exhaust the target’s contexts, the engine considers occurrences and adjacent segments that can coexist in a licensed parse. An authored rule target with no licensed occurrence receives its own diagnostic.

**Persistence.** A v7 phonology requires a `syllablePatterns` object keyed by constituent. Its values are arrays of alternative slot sequences, using the existing tagged matcher payloads. An empty object leaves all three constituents unconstrained. A margin with `[[]]` must be empty. Reject an empty alternative set, duplicate patterns, dangling phoneme or class references, and a zero-slot nucleus pattern. Earlier schemas provide an empty dictionary. Save as v7 when any variety declares patterns, using the v7 shape for every variety in that file.

The example above is stored as the following field inside the variety’s phonology.

```json
{
  "syllablePatterns": {
    "onset": [
      [],
      [{"kind":"memberOf","value":"C"}],
      [{"kind":"memberOf","value":"C"},{"kind":"id","value":"w"}]
    ]
  }
}
```

## Weight, stress and mora tone in version 8

A variety may declare a weight criterion, a primary stress rule and a moraic analysis independently. The weight-sensitive rule requires a weight criterion. Construction and loading validate that dependency and resolve inventory IDs used in the moraic analysis.

```swift
let hopi = try Phonology(
    phonemes: inventory,
    primaryStressRule: .initialIfHeavyOtherwiseSecond(allowFinal: false),
    weightCriterion: .longVowelOrCoda
)
let stressed = try hopi.assigningStress(to: syllables, lexicalStress: .preserve)
let realized = try hopi.realize(phonologicalWord: stressed)
```

**Weight and stress.** Both operations consume a supplied, validated parse. Under `.longVowel`, a long or overlong vowel in the nucleus makes the syllable heavy. Under `.longVowelOrCoda`, an occupied coda also suffices. If weight depends on a vowel whose quantity is unmarked, the error identifies its position. A vowel’s quality trajectory does not establish its length. Under the Hopi fixture, *hoˈnani* has a light initial syllable, *ˈsipmasmi* has a closed initial syllable and *ˈnaatɪhota* has a long initial vowel. A monosyllable receives primary stress. Setting `allowFinal` to false also gives disyllables such as *ˈko.ho* initial stress. [WALS §2.4](https://wals.info/chapter/16#2.4) · [Gordon and van der Hulst, *Word Stress*](https://harry-van-der-hulst.uconn.edu/wp-content/uploads/sites/1733/2021/04/168-Word-stress.pdf#page=11)

With `.preserve`, an authored primary overrides the regular position, secondary stress survives, and explicitly unstressed syllables stay unstressed. Successful assignment fills every remaining unannotated syllable as unstressed. For example, `[.primary, .unannotated]` becomes `[.primary, .unstressed]`, so an exact unstressed condition can select a phone on the second syllable. Multiple primaries or an annotation that blocks the predicted primary give a located error. With `.replace`, the result has primary stress on the predicted syllable and all other syllables are unstressed. Assignment returns a new word. Callers explicitly pass that word to realization.

The exact allophonic condition is encoded as `{"kind":"stress","stress":"primary"}`. It also accepts `secondary` and `unstressed`. The existing `inStressedSyllable` condition matches both primary and secondary. An unannotated syllable admits each concrete stress grade. Realization can still determine a phone if all completions agree.

**Mora occurrences.** The variety assigns one, two or three moras per listed nucleus ID. Each occurrence of a listed coda ID contributes one mora, including repeated occurrences. Onsets contribute zero under this analysis. An unlisted nucleus ID in a syllable whose moras are requested yields a located error. `moras(in:at:)` returns the ordered moras of the selected syllable, each with a zero-based address and the constituent and position of its supporting segment. A closed syllable can therefore be heavy for stress even when its coda contributes no tone bearer.

```swift
let analysis = MoraicAnalysis(nucleusMoras: ["aa": .two], moraicCodas: [])
let form = try PhonologicalForm(id: "naa-excerpt", syllables: [naa], moraTones: [
    MoraAddress(syllableIndex: 0, moraIndex: 0): .specified("H"),
    MoraAddress(syllableIndex: 0, moraIndex: 1): .toneless
])
```

In this excerpt from underlying Luganda *náa*, the two moras share one long vowel occurrence. An omitted annotation leaves the corresponding mora unannotated. A form may use syllable and mora annotations on different syllables. Assigning both tiers to the same syllable raises a validation error. [Hyman and Katamba, example (9)](https://linguistics.berkeley.edu/~hyman/papers/2010-hyman-katamba-luganda.pdf#page=5)

Standalone construction and decoding of a `PhonologicalForm` check syllable indices and reject negative mora indices. To validate a mora’s upper bound and the declared tone IDs, embed the form through the throwing `Language` initializer. Loading an embedded form performs these checks against its enclosing phonology.

**Persistence.** A v8 file requires the keys `weightCriterion`, `primaryStressRule` and `moraicAnalysis` in every phonology. JSON `null` denotes an undeclared setting. Each embedded form has both `syllableTones` and `moraTones`. Mora entries use the existing tone payload and add `moraIndex` to `syllableIndex`. The encoder sorts them by syllable and then mora. Earlier files retain their existing interpretation. Saving selects v8 if any variety uses a new feature. Swift clients recompiling exhaustive switches over rule conditions or configuration errors need to handle the additional enum cases. [Compatibility decision D2](architecture.md#decision-register)

## Syllabification and preference in version 9

`try phonology.syllabifications(of: ids)` returns a repeatable sequence of `PhonologicalWord` values. Zero elements means that every ID is known but the sequence has no licensed parse. One element gives a unique analysis. Several elements preserve the ambiguity. An empty input throws `EmptyPhonologicalWordError`. An unknown ID throws `UnknownPhonemeInSequenceError` with that ID and its first zero-based input index.

Each analysis divides the original occurrences into contiguous onsets, nonempty nuclei and codas. The complete alternatives from `syllablePatterns` determine which divisions are legal. An omitted constituent permits any inventory sequence there, subject to a nonempty nucleus. A variety can license consonantal nuclei. Two alternative patterns matching the same spans yield one structural analysis. All generated syllables start with unannotated stress. After selecting a parse, callers can pass it to the existing stress assignment and realization operations.

```swift
let ids = ["p", "eɪ", "s", "t", "ɹ", "i"]
let legal = try phonology.syllabifications(of: ids)
let preferred = try phonology.preferredSyllabifications(of: ids)
```

The English teaching fixture treats /eɪ/ as one diphthong phoneme. It licenses both *past.ry* and *pas.try*. Under the default `.unranked` preference, both operations yield both analyses. Setting `.maximalOnset` retains *pas.try* in the preferred results. This is a choice available to the fixture author. Maddieson reports disagreement among speakers about this division. [Maddieson, *Syllable Structure*, §1](https://wals.info/chapter/12#1)

The maximal-onset operation compares divisions with the same nucleus spans in the original sequence. In each gap it favors the longest onset that leaves a licensed preceding coda. Different choices of nucleus remain available, including different occurrences of the same inventory ID. Both operations enumerate results on demand in a repeatable order. Open patterns can license exponentially many analyses. Use `prefix(_:)` to inspect a bounded sample.

**Configuration.** The new field in a v9 phonology is `"syllabificationPreference": "maximalOnset"` or `"unranked"`. Every variety in a v9 collection must supply it. Versions 1–8 load with `.unranked`. Saving uses v9 when at least one variety selects `.maximalOnset`; the exhaustive operation is available to every profile, including earlier files. Generated parses stay transient until the caller selects one for an authored form.

## Consonant gesture timing in version 10

A consonant can specify when oral closure, nasal airflow and glottal constriction occur within one segment. Each gesture has at most one interval. `.initial` and `.final` describe intervals confined to the respective edge. `.throughout` spans the segment. Two gestures can overlap. The analysis assigns no duration in milliseconds or fraction of the segment.

```swift
let stop = Consonant(
    manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive,
    aspiration: .unspecified, gestureTiming: [.nasalAirflow: .initial, .oralClosure: .throughout]
)
let earlyNasal = Phoneme.Test.consonant(.gestureTiming(.nasalAirflow, .initial))
```

The consonant payload stores this description as `"gestureTiming": {"nasalAirflow":"initial","oralClosure":"throughout"}`. The predicate encodes as `{"kind":"consonantGestureTiming","value":"nasalAirflow","at":"initial"}`. It selects only consonants with that exact assertion. A nasal stop with airflow throughout and a consonant with no nasal timing annotation both fail the predicate. The same predicate works in phoneme classes, rule neighbour conditions and syllable-pattern slots.

**Segmentation.** Riehl gives Fijian [vuⁿdi] ‘banana’ with one medial prenasalized stop. The inventory assigns one ID to that stop. In a separate synthetic comparison, a form with onset IDs for /n/ and /d/ has two positions. A timing entry supplies no additional position for stress, tone, syllabification or neighbour selection. The initial interval in the Swift example is a qualitative fixture choice. [Riehl, example 1.2](https://conf.ling.cornell.edu/pdfs/Riehl-2008.pdf#page=25)

**Glottal timing.** Bird and colleagues document preglottalized resonants in Nuu-chah-nulth and postglottalized resonants in Nɬeʔkepmxcin. A synthetic pair holds oral place and manner fixed and moves glottal constriction from the initial to the final interval. The study also reports position-dependent timing in St’át’imcets. That case is reserved for review of the boundary between a fixed inventory description and a context-conditioned realization. Repeated gestures and medial-only intervals fall outside the three supported timings. [Bird et al., *Oral–laryngeal timing in glottalised resonants*](https://www.sciencedirect.com/science/article/pii/S009544700700037X)

**Underspecification.** The required `nasality` and `phonation` fields accept `"unspecified"` when the analysis supplies no overall category. An author can then specify a local interval independently. A scalar predicate such as `.nasality(.unspecified)` tests the authored category exactly. Existing English unspecified aspiration, Hindi specified aspiration and unmarked quantity retain their exact matches. Omitted gestures provide no timing evidence, including on an inventory member classified as nasal. Simultaneous primary places and ordered vowel qualities retain their existing representations.

**Persistence and Swift clients.** Omit `gestureTiming` when no intervals are known. A supplied object must have at least one entry with a recognized gesture and timing. Loading reports the source field for unknown, null or repeated entries. Saving selects v10 when any language authors a timing or uses a new scalar value, including in predicates alone. Files with earlier headers reject the new fields and values. The previous consonant initializer supplies an empty timing dictionary. Clients with exhaustive switches over `Consonant.Test`, `Phoneme.Nasality` or `Phoneme.Phonation` need to handle the added cases.

## Surface feature composition in version 11

Both `Phonology.realize` overloads accept feature-changing allophonic profiles. Each participating phoneme ID has one `SurfaceProfile`. Its rules reuse `AllophonicRule.Condition`. An internal `SurfaceSegment` starts with the inventory description of each occurrence. All matching rules read the original input. Assignments of the same value coalesce, and assignments to different features combine. Repeated occurrences of the same phoneme each start from the inventory.

```swift
let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
let profile = try SurfaceProfile(rules: [
    .init(conditions: [.inStressedSyllable], operation: .set(.quantity(.long))),
    .init(conditions: [.neighbour(next, matches: .feature(.nasality(.nasal)))],
          operation: .set(.nasality(.nasal)))
])
let phonology = try Phonology(phonemes: inventory, surfaceProfiles: ["vowel-id": profile])
```

A change can set a concrete value or copy a value from the adjacent underlying segment in its declared domain. Supported features are nasality, quantity and the full set of consonant primary places. Copying place preserves the target’s manner, phonation, secondary articulations and gesture timing.

**Transcription.** LingvaKit uses the composed features to render the supported cases below. Each requires modal phonation and explicit short or long quantity. A long segment takes `ː`. An opaque phoneme ID such as `vowel-id` works throughout.

| Segment | Requirements | Rendering |
| --- | --- | --- |
| Simple vowel | A single vowel quality with unmarked tongue root. The supported qualities are open front unrounded, close front unrounded and close back rounded. Nasality is explicitly oral or nasal. | The bases are a, i and u respectively. A nasal vowel takes a tilde before any length mark, yielding forms such as [ãː]. |
| Nasal stop | Nasal, unaspirated, pulmonic egressive, with one primary place, no secondary articulation and no gesture timing. | Bilabial [m], labiodental [ɱ], alveolar [n] or velar [ŋ]. |

An optional transcription exception matches the final values of **all** features the target’s rules can write. A matching exception supplies the phone directly, including for a shape outside the built-in table. One source of lengthening and another of nasalization can therefore produce four transcriptions without any exception rows.

**File format.** Each v11 phonology has a `surfaceProfiles` dictionary. Each declared target requires a nonempty `rules` array and an `overrides` array. This excerpt lengthens a stressed open-mid vowel. The author supplies its long transcription because the built-in table covers three other vowel qualities. A short transcription can be added as another row.

```json
{
  "surfaceProfiles": {
    "open-mid-vowel": {
      "rules": [{
        "conditions": [{"kind":"inStressedSyllable"}],
        "operation": {"kind":"set","value":{"kind":"quantity","value":"long"}}
      }],
      "overrides": [{"values":[{"kind":"quantity","value":"long"}],"phone":{"id":"ɛː"}}]
    }
  }
}
```

A copy operation uses `{"kind":"copy","feature":"primaryPlaces","from":{"direction":"next","domain":"samePhonologicalWord"}}`. Individual and class-based fixed-phone rules continue to use their existing `Phone` outputs. The loader rejects a target that has both a surface profile and an effective fixed rule or elsewhere phone. An empty profile dictionary permits earlier varieties to share a v11 configuration. Saving uses v11 when at least one variety declares a surface profile.

**Authoring diagnostics.** A neighbour reference error identifies the surface target, rule, condition and offending value. File errors use the rule and condition indices as written. In-memory errors use the order in which the sets would be saved. A rule with contradictory conditions can load successfully and appear in `authoringDiagnostics` as `.unreachableFeatureChange(target:rule:reason:)`. A target with no slot in any licensed syllable receives `.unlicensedTarget(target:)`. Swift clients with exhaustive switches over `Phonology.Diagnostic` need to handle the new feature-change case.

**Outcomes.** An isolated syllable can leave a donor outside the supplied input. The evaluator considers the licensed completions, including different feature values on neighbours that satisfy identical conditions. If the results disagree it returns `.undetermined`. A definite conflict, missing donor, incompatible feature, unspecified required donor value or transcription failure throws `SurfaceRealizationError` with the target ID and zero-based segment index. For a transcription failure the error also retains the composed features and identifies what the renderer lacked. A phoneme without any fixed rules or surface profile yields `.unmapped`.

| Acceptance fixture | Expected observation |
| --- | --- |
| Synthetic short oral /a/ with independent stress lengthening and pre-nasal nasalization | Neither trigger gives [a], stress alone [aː], a following nasal alone [ã], and both together [ãː]. |
| Central Castilian *banco* and *envuelto* | One coda nasal rule reads the following stop across a syllable boundary and copies its primary place. The nasal surfaces as [ŋ] before /k/ and [m] before /b/. |
| Synthetic doubly articulated donor | Copying a bilabial–velar donor preserves both places. The recipient retains its own manner and other features. |
| Synthetic conflicting length writes | Equal assignments give one result. Incompatible assignments identify quantity as the disputed feature. |

The Castilian fixture checks the coda nasal of each word. *Ánfora* before /f/ is reserved for independent review with a broader trigger class. [Martínez-Celdrán, Fernández-Planas and Carrera-Sabaté, pp. 258–259](https://doi.org/10.1017/S0025100303001373)

## Nonlocal selection and ordered stages in version 12

Batch 7 addresses two questions. Which occurrence supplies a feature when a trigger is several segments away? When can a rule see a change made by another rule?

**Search.** A `SegmentSearch` uses an existing neighbour direction and domain. It carries an eligible-donor matcher, a set of transparent matchers and a set of blocker matchers, all using `Phoneme.Match`. Start one occurrence away from the target and scan in the declared direction. An explicit blocker ends the search. Otherwise select the first eligible occurrence, pass a transparent occurrence, or stop at any unclassified occurrence. A domain edge ends the search. An unsuccessful search suppresses the rule. A selected donor whose required value is unspecified produces a located error.

Attach the search to the feature-changing rule so the same selected occurrence can condition a set operation or supply the value for a copy. Existing adjacent copies retain their current missing-donor errors. The following Swift example copies nasality from the selected occurrence.

```swift
let followingVowel = SegmentSearch(
    direction: .next, domain: .samePhonologicalWord,
    eligible: .feature(.isVowel), transparent: [.id("t")], blockers: [.id("k")]
)
let harmony = AllophonicRule.FeatureChange(
    conditions: [], stageID: "harmony", trigger: followingVowel,
    operation: .copyFromTrigger(.nasality)
)
```

**Stages.** Declare stage order once for a variety so a change on one target can feed a rule on another. `Phonology.processStages: [ProcessStage]` entries have a unique ID and an input policy. Each stage runs once over the entire word. Its rules and targets all see the same read-only snapshot. Matching changes combine as in batch 6, including conflicts. Each stage updates the accumulated surface description and preserves features it leaves untouched. The last stage completes before transcription.

```swift
let stages = [
    ProcessStage(id: "nasalize", input: .underlying),
    ProcessStage(id: "harmony", input: .previousStage)
]
```

An underlying read uses the original phoneme descriptions for predicates and copies. A previous-stage read uses the preceding surface features for eligibility, transparency, blocking, feature tests, class predicates and donor values. Inventory IDs, target ownership, syllable structure and occurrence indices remain stable. Fixed-phone outputs keep their existing interpretation. Only the underlying feature description is available when a fixed-phone target serves as a donor.

**File format.** Schema 12 adds the ordered `processStages` array to the phonology. A feature change may name a stage, declare a trigger search, or do both. The following excerpt shows the additional fields on the harmony rule above.

```json
{
  "conditions": [],
  "stage": "harmony",
  "trigger": {
    "direction": "next", "domain": "samePhonologicalWord",
    "eligible": {"kind":"feature","value":{"kind":"isVowel"}},
    "transparent": [{"kind":"id","value":"t"}],
    "blockers": [{"kind":"id","value":"k"}]
  },
  "operation": {"kind":"copyFromTrigger","feature":"nasality"}
}
```

Rules without a stage assignment run together in the initial underlying pass. Existing schema 1–11 configurations preserve their results and minimum writable version. Every v12 variety declares `processStages`, using an empty array when it has no named stages. The loader retains literal IDs, rejects duplicate stage IDs and unknown stage or matcher references, and identifies the rule when a copy-from-trigger operation lacks a search. A mixed-variety file uses the latest version required by any of its entries.

**Observing a derivation.** Use the existing complete-word realization call for final phones. `trace(phonologicalWord:)` also identifies the stage, authored rule value and zero-based target index for each applied change. Each change carries the selected trigger index and the value donor’s index when applicable. This distinguishes repeated occurrences of the same ID. Within a stage, trace display order confers no rule priority. Unannotated stress must have a consistent value for all occurrences of the same syllable in each possible derivation. When the phones agree across stress assignments, the trace returns the agreed realization. Its `guaranteedChanges` set contains changes shared by every assignment and `possibleChanges` contains the additional changes seen in some assignments.

**Word boundaries.** For a variety with process stages or nonlocal triggers, pass a complete word to `realize(phonologicalWord:)`. For a one-syllable word, pass `[syllable]`. Passing only a fragment through `realize(_:)` throws `CompletePhonologicalWordRequiredError` because both a donor and the evidence for its earlier change can be outside the fragment. Existing varieties retain both realization overloads.

| Fixture | Expected result |
| --- | --- |
| Synthetic short oral /a/ followed by /t/ and nasal /ĩ/ | The search selects occurrence 2 across transparent /t/. Target 0 surfaces as [ã]. A closer eligible oral vowel takes precedence over a farther nasal one. An intervening blocker or a word edge leaves the target oral. |
| Synthetic feeding | Stage 1 nasalizes a stressed donor. Stage 2 copies its nasality across /t/. Reading the preceding stage yields [ã] on the target. Reading the underlying form yields [a] on the target and retains the donor’s stage 1 nasalization. Moving both rules into one stage also prevents feeding. |
| Paraguayan Guaraní *kytĩ* ‘cut’ | Check the earlier vowel’s regressive nasalization across /t/ from the stressed nasal vowel. In this analysis unstressed vowel nasality is underlyingly unspecified. An explicit transcription can render [ɨ̃] outside the built-in table. The synthetic blocker belongs to a different profile. Reserve the ‘hit’ example with transparent /p/ for independent review. [Russell, examples 9a–b](https://www.cambridge.org/core/journals/phonology/article/corpusbased-study-of-variation-in-and-extension-of-two-paraguayan-guarani-nasalisation-patterns/383155A8CDAD934993D2BF80B41E69A6) |

## Sequence correspondence in version 13

A variety can declare `Phonology.sequenceRules` for word-level insertion, deletion, coalescence, splitting and reordering. Segmental correspondence relates **occurrences**. The first and third /a/ in a word have separate input indices. A transcribed output can list both as sources, and a single input can contribute to multiple outputs.

```swift
let finalMP = try SequenceRule(
    id: "final-mp", pattern: [.id("m"), .id("p")], atEnd: true,
    output: [.init(material: .input(0), placement: .input(0), moras: .inherit(0))]
)
let trace = try phonology.trace(form: form)
let outputsOfFinalP = trace.alignment.inputOutputs[3]
```

**Application.** Rules match nonempty contiguous patterns against inventory occurrences in the complete input word. Optional word-edge anchors restrict where a match may begin or end. Matches use the same original input across all rules. Each disjoint span is rewritten once. Overlapping matches report a conflict. An unmatched occurrence keeps its ordinary allophonic realization. Reusing an input carries the result of its fixed-phone rules or feature stages. An explicit phone supplies the output transcription directly. Earlier feature changes are traced in input coordinates, including writes on superseded occurrences. Only retained input material needs an input phone transcription. Sequence outputs never feed back into feature stages or other sequence rules in this batch.

**Output and trace.** Every output chooses its material, its place in the surface syllables, and its mora correspondence. Source offsets in a rule are relative to its matched span. Copying an input retains its occurrence identity. An explicit phone supplies a list of zero or more sources. An empty replacement deletes its matched inputs. An output can take an existing slot, select a constituent in an existing syllable, or join a locally named new syllable. Output order determines surface order. A surviving syllable must have a nucleus and contiguous, ordered constituents. The complete word may have no output after deletion. An input without realization rules still has an aligned `.unmapped` output when it is retained.

`realize(phonologicalWord:)` returns the surface syllables. `trace(phonologicalWord:)` also reports bidirectional links, applied rule spans and the source syllable of each surface syllable. Feature-change target and donor indices still address the input word. A sequence application identifies its range in both words. Both ranges use zero-based segment offsets and exclude their upper bounds. An isolated syllable is insufficient for a variety with sequence rules.

**Prosody.** A sequence-aware word trace exposes surface stress and mora links. Passing an authored form to `trace(form:)` also projects its lexical tones. A surviving syllable carries its original stress and syllable tone. A new syllable starts unannotated. Segment ancestry alone cannot tell whether a mora survived fusion or splitting. A rule can inherit a source segment’s moras or explicitly list an ordered mixture of new and source moras. A source mora reference identifies its segment and ordinal on that segment. An annotation with no unique destination remains available under its original address. When a moved mora would acquire a tone inside an already tone-annotated surface syllable, the syllable keeps its annotation and the mora tone remains unresolved. Reordering can move a tone-bearing mora independently of syllable stress. The input form retains its lexical analysis.

Phone-only realization checks explicit source-mora references on applied outputs. A missing count on an unrelated retained segment does not prevent returning its phone. A trace also resolves inherited mora links and can require that count. For a form with lexical tone, the known prefix of a syllable establishes each source mora up to the first missing count. In /ai/, if /a/ has one mora and final /i/ is deleted, H on source mora 0 follows /a/ to surface mora 0 even when /i/ has no declared count.

The authoring diagnostic `unreachableSequenceSlot(ruleID:index:)` identifies a pattern slot that no underlying inventory member can fill. Its index is zero-based. The rule remains available for a later inventory change.

**Configuration.** Schema 13 adds a required `sequenceRules` array to each phonology. Earlier configurations keep their existing minimum writable version. The Central Catalan fixture uses word-final /mp/ in *camp* ‘field’ and medial /mp/ in *campet*. The final /p/ in *camp* has no output, while /m/ remains in its coda. The separate final /nt/ reduction in *punt* ‘point’ is reserved for independent review. This fixture covers the cited cluster and variety. [Mascaró, §6, examples 25–26](https://pure.mpg.de/rest/items/item_401169_4/component/file_401168/content#page=77)

For the *camp* rule, the JSON offsets below refer to the two positions of the matched /mp/. Offset 0 keeps /m/ and its slot. Offset 1 has no output.

```json
{
  "id": "final-mp",
  "atStart": false,
  "atEnd": true,
  "pattern": [{"kind": "id", "value": "m"}, {"kind": "id", "value": "p"}],
  "output": [{
    "material": {"kind": "input", "segment": 0},
    "placement": {"kind": "input", "segment": 0},
    "moras": {"kind": "inherit", "segment": 0}
  }]
}
```

## Variation and lexical exceptions in version 14

A variety can license an unordered set of at least two distinct phones for a particular phoneme in a shared context. Each `AllophonicVariation` uses the same conditions as an ordinary allophonic rule. In the American English teaching fixture, both occurrences of /p/ in *pip* have the same inventory ID. The initial occurrence has an aspirated realization. For the final occurrence after /ɪ/, the author licenses audible release [p] and no audible release [p̚]. This example models oral release. Relative frequency, preglottalization and selection by speaker or register are outside this declaration. [Hayes, *Allophones of American English*, §§25, 29 and 35](https://brucehayes.org/103/Allophones2/AllophonesOfAmericanEnglish.pdf#page=6)

```swift
let finalP = try AllophonicVariation(
    conditions: [
        .atWordEdge(.end),
        .neighbour(.init(direction: .previous, domain: .sameSyllable), matches: .id("KIT"))
    ],
    outputs: [Phone("p"), Phone("p̚")]
)
```

| Evidence at the occurrence | Result |
| --- | --- |
| The matching declarations agree on one phone | `.realized(phone)` |
| The matching declarations agree on the same explicit set of alternatives | `.variants(phones)` |
| Fully known context admits declarations with unequal output sets | `.ambiguous(phones)`, with competing declarations available in `authoringDiagnostics` |
| Missing stress or word context changes whether the variation applies | `.undetermined` |
| No rule or elsewhere phone supplies an output | `.unmapped` |

Both multi-phone results use deterministic phone-ID order. When every compatible completion gives a conflict, the result reports the phones shared by every conflict if at least two survive. Otherwise it reports uncertainty. This holds for mixtures of fixed and variation rules as well as fixed-only profiles. A mixture of licensed variation and conflict across completions yields uncertainty even when the phone sets coincide. Swift clients with exhaustive switches must handle `.variants` on `PhoneRealization` and both `.conflictingOutputs` and `.unreachableVariation` on `Phonology.Diagnostic`. A conflict diagnostic names the inventory member and the two authored declarations, including the original class ID and output table for a class rule. A warning requires a context in which both rules apply, with the same neighbours, constituent and stress. An elsewhere phone applies only when every ordinary and variation rule misses.

**Form identity.** A future lexical entry can refer to a form through its owning language and `PhonologicalForm.ID`. `Language.realize(formID:)` looks up that exact record and returns its surface syllables. `Phonology.realize(form:)` accepts the form directly. Both apply its lexical phone exceptions and check explicit sequence-rule mora references. `Language.trace(formID:)` additionally requests prosodic correspondence, which can require mora counts on retained segments. `PhonologicalForm.phoneExceptions` maps zero-based input segment indices to a fixed phone and the expected underlying phoneme ID. In a synthetic pair of forms with identical /pɪp/, an exception at index 2 on one record can require released [p]. Reordering or copying that input material carries the exception to each reused output. Deletion yields no segment. An explicit replacement supplies its own phone even if it cites the exceptional input as a source. The exception changes final transcription only. Feature-stage evidence, segment correspondence and prosody retain their usual interpretation. Realizing a bare word uses general rules.

**Configuration.** Schema 14 adds a required `variationRules` dictionary on every phonology and a required `phoneExceptions` array on every stored form. Each exception row contains `inputIndex`, `phoneme` (the underlying ID) and `phone` (its exceptional realization). Earlier configurations keep their minimum writable version. In particular, a v5 file with competing class and phoneme rules still returns `.ambiguous` after reopening. The Mojeño Trinitario pair *vich’o* and *wich’o*, which share underlying /ˈwitʃʔo/ and differ in initial /w/ realization, is reserved for independent review. [Rose, “The labio-velar approximant /w/”](https://www.cambridge.org/core/journals/journal-of-the-international-phonetic-association/article/mojeno-trinitario/8BD8F413069BDC73EE0906A27BF755D8)

## Phrase phonology in version 15

A `PhonologicalPhrase` stores an ordered list of language-local form IDs and one juncture for each adjacent pair. Repeating an ID creates another occurrence of the same form. A `.word` juncture permits cross-word rules. A `.prosodicBreak` blocks them. `Language.phonologicalPhrases` stores named readings, so a client can reopen a reading or provide a phrase directly.

```swift
let connected = try PhonologicalPhrase(
    id: "greeting", forms: ["ni", "hao"], boundaries: [.word],
    intonation: [.init(label: "fall", anchor: .boundary(2))]
)
let trace = try language.trace(phrase: connected)
let lexical = trace.wordTraces.map { $0.prosody?.syllableTones[0] }
let derived = trace.prosody.tones
```

**Word boundaries and phones.** `PhrasePhonology.SegmentRule(target:following:output:)` compares exact surface phones. Every juncture reads the word-level results before any phrase changes, including lexical exceptions and inserted segments. In the synthetic fixture, final [n] becomes [m] before the next word's initial [p]. A break retains [n]. A fully deleted word keeps its occurrence and blocks the process at its empty edge. The phrase output preserves the word and segment indices, so each resulting phone can be located with the corresponding word trace's alignment.

| Input for an eligible final [n] | Surface result |
| --- | --- |
| Complete one-word phrase | [n] |
| Same word with the following context open | `.undetermined` |
| Next word begins with [p] across a word juncture | [m] |
| Next word begins with [p] after a prosodic break | [n] |

`Language.realize(phrase:)` and `realize(phraseID:)` return phones without requesting mora projection. Their trace counterparts additionally return the word-local traces, phrase tones and projected intonational events. Phrase calls default to a known right boundary. Passing `openRight: true` leaves the right context unknown and rules out an intonational event anchored to that unconfirmed boundary. Standalone word realization keeps the following phrase context open. A complete singleton phrase supplies a citation boundary. Profiles without phrase rules retain their earlier word results.

**Tone and intonation.** A `PhrasePhonology.ToneRule` matches the final surface syllable's projected lexical tone and the first syllable's tone in the next word. Each juncture reads the same lexical snapshot. All three rule categories are validated against the variety's tone inventory. A missing trigger annotation leaves a consequential tone change undetermined. An explicitly toneless syllable supplies a known nontrigger. Word traces preserve the lexical associations, including existing mora-tone evidence.

For the Mandarin teaching fixture, both words in *nǐ hǎo* have lexical T3. The connected reading derives T2 on the first word and retains T3 on the second. The fixture establishes the two-syllable categorical alternation. Longer T3 strings can depend on prosodic and morphosyntactic grouping, and the surface categories do not specify an acoustic pitch contour. The independent review fixture is *mǎi mǎ* ‘buy a horse’. [Mandarin third-tone sandhi, §2](https://par.nsf.gov/servlets/purl/10334134#page=5) · [Féry, example 37b](https://caroline-fery.de/papers/2017/Fery_Prosody%20and%20%20Intonation2015.pdf#page=155)

Each intonational event uses a variety-declared label. An accent addresses a word occurrence and one of its input syllables. A boundary event addresses the left edge (0), the right edge (the word count), or an internal prosodic break. Projection carries a surviving syllable's event to its surface index and retains a displaced event with a nil surface anchor. Two synthetic boundary labels on the same Mandarin words exercise independent readings while preserving the same lexical and derived tones. [Intonational associations](https://www.phon.ox.ac.uk/jcoleman/intonation.htm)

**Configuration.** Schema 15 requires a `phonologicalPhrases` dictionary on each language and a nullable `phrasePhonology` field on its phonology. A profile stores ordered segment and tone rule arrays, plus accent and boundary label sets. Each target and following value can have only one output on its tier. Both an explicitly empty profile and a stored phrase require version 15. A variety without either can still save at its previous minimum version.

## Cross-constituent phonotactics in version 16

`Phonology.forbiddenJunctures` contains a variety’s declarations in authored order. Each declaration forbids a pair even when the ordinary constituent patterns license each side. Both operands use `Phoneme.Match` and can select an inventory ID, feature or reusable class.

```swift
let contact = ForbiddenJuncture(kind: .codaOnset, left: .id("s"), right: .id("t"))
let finalCoda = ForbiddenJuncture(kind: .nucleusCoda, left: .id("yu"), right: .id("m"), scope: .wordFinal)
```

| Juncture | Left occurrence | Right occurrence |
| --- | --- | --- |
| `onsetNucleus` | Last onset member | First nucleus member of the same syllable |
| `nucleusCoda` | Last nucleus member | First coda member of the same syllable |
| `codaOnset` | Last coda member | First onset member of the immediately following syllable in the same word |

An empty constituent supplies no pair. The default scope is `anywhere`. A `wordInitial` restriction applies when the left syllable starts the word. A `wordFinal` restriction applies when the right syllable ends it. Thus the contact in /as.ta/ qualifies for both scopes, while the contact in /ka.as.ta.ka/ qualifies for neither. Word boundaries end the check, including when a phrase connects adjacent words for phonetic realization.

**Validation and parsing.** `Phonology.validate(phonologicalWord:)` checks inventory references, then constituent patterns, then junctures. A `PhonotacticError.Reason.forbiddenJuncture` carries the declaration index and the left occurrence. The error’s syllable, constituent and position identify the right occurrence. Stored forms use the same validation, with decoding errors pointing to the right occurrence in the form. When multiple declarations forbid the same pair the first one in the array identifies the failure. An isolated syllable can occupy any licensed word position. Passing it as a complete one-syllable word fixes both edges. A fragment that fits no legal word can raise `Syllable.ValidationError.noLicensedWordPosition`.

Syllabification returns only divisions that pass the juncture checks. With /n.s/ forbidden, /an.sta/ is illegal and maximal onset can select /ans.ta/. Allophonic diagnostics and isolated realization consider the possible neighbours of the same occurrence together. For an isolated syllable, phrase rules contribute only in licensed word-final completions. A sequence diagnostic with both word anchors requires one licensed match spanning the whole word. Declarations refer to underlying segments. Inserted phones and phrase-level substitutions do not re-trigger phonotactic validation.

**Configuration.** Version 16 requires the `forbiddenJunctures` array in every phonology in the file. Each row has `kind`, `left`, `right` and `scope`. Duplicate declarations and unknown references fail at the offending row or field. A variety without declarations can still save at its previous minimum version. Swift clients with exhaustive switches over `PhonotacticError.Reason` or `Syllable.ValidationError` need to handle the new cases.

**Cantonese fixture.** A small profile drawn from the published Jyutping finals chart admits `yun` and `im`. Both codas are independently legal. The profile forbids `yu` followed by the bilabial coda, rejecting the synthetic control `yum`. The two letters in `yu` identify one nucleus occurrence in this fixture. [Linguistic Society of Hong Kong finals chart](https://lshk.org/jyutping-scheme/)

## Grammar-conditioned phonology in version 17

`AnalyzedPhonologicalPhrase` wraps a phrase reading with caller-supplied morpheme occurrences. Each occurrence has a grammar-owned morpheme ID, a grammatical word occurrence ID, and one or more ordered spans of underlying segments. It can assert a prosodic host by giving the host word index. Omission leaves hosting unasserted. Offsets refer to form occurrences, so multiple uses of one form ID keep their own spans and memberships. A host may differ from the word containing the occurrence’s segments. Resolution requires complete, nonoverlapping coverage of those segments. An invalid span, host, or coverage reports its location. The overlay is runtime input supplied by the caller.

`Phonology.grammaticalRules` selects a phone at the first underlying segment of a morpheme. Each rule has an ID, a preceding morpheme ID, an inventory target matcher and an output phone. The trigger owns the immediately preceding segment in the supplied analysis. A declared prosodic break blocks this matcher. The same rule can operate within a phonological word or across an ordinary word juncture. Grammar parsing and selection of a prosodic host are upstream decisions.

`Language.realize(analyzedPhrase:)` and `trace(analyzedPhrase:)` apply this selection to word-local transcription before ordinary phrase rules read their inputs. Calls with a plain phrase evaluate without grammatical selections. Lexical phone exceptions take precedence. Multiple distinct grammatical outputs yield ambiguity, while matching rules that agree all contribute evidence. Sequence outputs that copy the original input can carry its selection to the surface. Explicit replacement phones and deletions supply no applied grammatical phone evidence. The analyzed trace exposes the overlay, the rule and both occurrences for each surviving selection, and the ordinary phrase trace.

Configuration version 17 requires a `grammaticalRules` array for every variety in the file. The loader rejects duplicate rule IDs, empty IDs and dangling target inventory or class references. The caller’s grammar supplies the morpheme IDs. The phonology configuration does not own that inventory. Welsh `ei gath` and `ei chath` exercise the same sound sequence with different grammatical triggers. The Chintang fixture checks separate segment spans and changes of host while retaining grammatical membership. [Linguistic cases](phonology-follow-up-roadmap.md#12-give-phonological-rules-grammatical-context)

## Expanded word stress in version 18

The existing initial and Hopi strategies retain their rules and file representation. `PrimaryStressRule.fixed(edge:offset:)` counts zero-based positions from either edge. A short word uses the furthest available position from that edge. `weightSensitive(edge:window:fallbackOffset:weight:)` looks for the nearest heavy syllable within the window and uses its declared fallback if no candidate is heavy. The available syllables bound the window and fallback on short words. The weight declaration selects vowel length, a coda matching any of the declared selectors, or either. The rule owns that declaration, so the legacy `weightCriterion` cannot also be supplied. A vowel’s quality trajectory does not establish its length.

`Phonology.analyzingStress(in:lexicalStress:)` returns the assigned word and any binary feet. With `alternatingSecondaryStress`, regularly stressed positions alternate to the left from the selected primary. Where there is room for a pair, the first syllable is the foot head. A final primary can anchor the alternation without forming a binary foot. Preserving lexical stress keeps annotated secondary and unstressed positions while retaining parity. An authored primary anchors the regular pattern. Replacement ignores the input annotations. `assigningStress(to:lexicalStress:)` returns the assigned word alone.

Configuration version 18 adds the required Boolean `alternatingSecondaryStress` and accepts the expanded primary stress cases. Coda weight declares a nonempty `codas` list of inventory matchers. Duplicate selectors and dangling references fail at the offending array item. Earlier files keep their minimum writable version when they use the older strategies. Swift clients with exhaustive switches over `PrimaryStressRule` must handle its two new cases. Polish tests fixed penultimate placement, Inga tests different contributions from sonorant and obstruent codas, and Warao tests right-to-left alternation on words of different lengths. [Polish and Inga cases](phonology-follow-up-roadmap.md#13-extend-regular-word-stress-assignment) · [Warao, Kager Appendix A.2](https://roa.rutgers.edu/files/514-0402/514-0402-KAGER-0-0.PDF#page=15)

## Prosodic phrasing and intonation in version 19

A `PhonologicalPhrase` can carry authored `phrasing` tiers named by the variety's description. A tier lists the interior word junctures that divide it into groups. The outer edges are implicit. Arrange the tiers from most finely divided to broadest. Every broader tier's break must also occur in each narrower tier. Several tiers can mark the same edge.

`Anchor.prosodicEdge(level:index:)` marks the edge of a specific authored level. An existing unqualified interior boundary event still requires a legacy prosodic break. Syllable accents keep their original address and project through the existing syllable alignment. Grouping and categorical intonation are authored. They need no lexical tones. Open readings cannot anchor a boundary event at an unconfirmed right edge.

A `PhrasePhonology.ScopedSegmentRule` uses exact phones and reads the preceding final phone to select the following word's first phone within its named level. It uses the pre-phrase snapshot. A declared prosodic break blocks this process. An omitted level leaves its membership unknown, so a consequential rule can make the output undetermined. If changes from opposite directions prescribe different phones for a single segment, both outputs contribute to the conflict. In Jun's Korean example (15), the preceding final [k] triggers [p͈] in one accentual phrase. In the split reading, both words stay in the same intonational phrase and the onset remains [p]. [Jun, figures 5–6](https://linguistics.ucla.edu/people/jun/papers%20in%20pdf/Jun-Phonology1998.pdf#page=21)

The grouped reading or a profile with scoped rules requires schema 19. Existing configurations with flat phrases keep their minimum writable version. Swift switches over `PhonologicalPhrase.Anchor` must handle `.prosodicEdge`.

## Cross-word voicing assimilation in version 20

`PhrasePhonology.VoicingAssimilation` groups observed initial phones into voiced, voiceless and explicitly unspecified donors, and pairs eligible final phones that differ only in categorical voicing. These authored pairs supply the transcription for either feature value and allow an analysis to preserve place and manner without interpreting IPA strings. The rule reads the actual surface phones after word-level processing, including lexical exceptions. The initial onset supplies voice to the final segment of a preceding coda across an ordinary juncture. A following word with no initial onset supplies no donor, and an empty word or a prosodic break blocks the juncture.

An applicable exact rule takes precedence for its concrete pair, including a rule that writes the original phone. An explicitly unspecified or unknown donor is handled by checking compatible results. The engine retains agreement and reports uncertainty when the outcomes differ. This is a categorical two-edge process covering cases such as Catalan `cap de colla` and `barret girat`. Prevocalic voicing and propagation through whole clusters require separate rules. [Alsina, example 13a](https://www.upf.edu/documents/2843750/248422803/Catalan/f7490f0b-fe5e-bb4e-44ed-2d42cd7bbe6c#page=16)

The optional `voicingAssimilation` declaration requires schema 20 when present. Its phone pairs and donor classifications are persisted as variety data. The loader rejects overlapping classifications and competing counterpart assignments.

## Tone association and cyclic sandhi in version 21

An authored phrase reading can supply a `PhraseToneAnalysis` in schema 21. Each tone occurrence has a reading-local identity and may begin associated with syllable or mora occurrences, or float without an initial bearer. Several tone occurrences on one bearer form an ordered sequence of tonal targets. One occurrence can also associate with several bearers. Explicit tonelessness and absence of an annotation carry different information. `PhraseProsody.toneTrace` preserves the authored associations, projects through syllable and mora alignment, and exposes the derived associations alongside intonation. At the same bearer, authored targets take precedence over a legacy categorical value. Explicit pitched and toneless assertions at the same lexical bearer conflict.

Word-local docking can append tones or replace the associations on the final surviving source syllable of the selected word. A lexically toneless bearer can gain a grammatical tone. Appending to an unannotated bearer records the known grammatical targets and marks the full contour incomplete. When consecutive targets fuse, the realized target keeps both source identities. The Kalabari fixtures retain the shared lexical L on the first bearer of `lẹ̀gị̀` and preserve both H sources on the final bearer of `ḍùkó`. Both imperative fixtures expose the tonal projection L.HL. The attested imperative also lengthens the final vowel. Duration is outside this tone derivation. [Rolle and Harry, table 2](https://www.phondata.org/index.php/pda/article/download/82/67#page=5)

Categorical sandhi can run once per supplied phrasing level in fine-to-broad order. Each cycle reads a snapshot and writes its changes together in the named groups. Later cycles read the preceding cycle's output. A hard prosodic break stops adjacency. The cycle plan applies to a closed phrase reading. The Mandarin fixtures distinguish the authored domains of `zǎo diǎn zǒu` and alternative groupings of `xiǎng mǎi hǎo jiǔ`. They represent the derived sandhi category separately from lexical Tone 2. [Chen, examples 10–12](https://journals.linguisticsociety.org/proceedings/index.php/amphonology/article/download/4881/4662/9215#page=3)

Use `PhonologicalPhrase.validateReading(forms:phonology:)` for tone IDs and input mora coordinates against an owning phonology. Use `PhraseProsody.withToneTrace(intonation:tones:toneTrace:)` when constructing a prosody value with an explicit trace. `reading.validate` and `PhraseProsody.init` still refer to the original public entry points.

## Nonlocal phonotactics in version 22

Schema 22 persists `Phonology.nonlocalRules`. Each `NonlocalPhonotacticRule` uses two existing `Phoneme.Match` selectors, an order and bounds on the number of intervening occurrences. A word-scoped rule counts the complete underlying word sequence. A root-scoped rule counts an explicitly supplied ordered list of radical positions in that sequence. A gap of zero means adjacent in the selected domain. A discontinuous root can therefore span vowels or other material without counting those segments as radicals.

`Phonology.evaluatePhonotactics(of:roots:)` reports hard violations and finite penalties separately. Each hit identifies its declaration, domain occurrence, two underlying indices, and distance. An absent root analysis leaves root checks unevaluated. Ordinary validation and syllabification enforce categorical word rules. Validation raises `NonlocalPhonotacticError` with both syllable locations. Parsing returns no syllabifications for a forbidden underlying sequence. A fragment and its neighboring choices must share a legal word for realization or a rule diagnostic. Use the evaluation result to compare scores among structurally legal candidates.

The Arabic fixture gives adjacent labials a stronger illustrative penalty than a pair with one intervening radical. The independently attested root `b-s-m` remains eligible and receives the weaker score. The corpus frequencies motivate the direction of the preference. The weights serve as test values. [Frisch et al., table I](https://www.phon.ox.ac.uk/jpierrehumbert/publications/similarity_OCP.pdf#page=8) · [Lane's lexicon, بسم](https://lisanulquran.net/lane/explorer/roots/0108-bsm)

## Connected speech in version 23

`PhrasePhonology.connectedSpeechRules` adds an opt-in structural pass for adjacent authored word occurrences. Each `ConnectedSpeechRule` names its edit, lexical form selectors and an optional phrasing level. A rule requires an empty receiving onset. It can move the preceding final coda occurrence, realize a licensed latent phone in the onset, or elide a coda-free single-nucleus final syllable and transfer its onset. Form selectors identify stored phonological forms. They can admit every form, select an explicit set, or exclude a set. Eligibility comes from authored forms and conditions. The engine does not inspect spelling. [French liaison, enchaînement and elision](https://roa.rutgers.edu/article/view/719.html)

The pass selects all edits from the surface phone snapshot after word-level and existing phrase rules have run. Exact guards consider compatible phones before reducing them to the surface phone summary. Edits apply together, and newly inserted or moved segments do not feed a second rule. A hard break or an empty intervening word blocks the juncture. Competing edits, an omitted grouping where it matters, and an unresolved edge that could move or delete visible material report the affected boundary.

An open reading tests possible continuations from the variety's stored forms. A continuation must match the lexical selector, provide an empty receiving onset after word realization, and jointly support the preceding phone guard. The supplied grammatical analysis applies to the visible prefix. Latent insertion at an unseen onset can leave the visible prefix fully determined. Stored form realization and tracing through `Language` use the same open-edge check. A complete singleton supplies a citation boundary.

`PhraseRealizationTrace.connectedSpeechAlignment` maps each final segment to a word-local output occurrence or to the rule and preceding word that licensed its insertion. Compose this map with `wordTraces` to recover underlying input provenance. Word occurrence indices remain stable when elision leaves a word empty. The surviving syllable bears its original annotations. A syllable that disappears has no surface accent or tone bearer. A coda mora is lost when its segment becomes the next onset, and surviving moras keep their associations and are renumbered within their syllable. An edited reading projects lexical mora annotations even when the phrase supplies no tone analysis. `prosodyBeforeConnectedSpeech` retains the pre-edit evidence. The final prosody keeps boundary events on their authored junctures.

## Integrated language descriptions in version 24

A language entry can carry `description` alongside its existing phonology, form, phrase, family, and relation fields. The description contains optional `words`, `clauses`, and `writing` objects, plus `readings` and `clauseReadings` arrays. A collection can mix entries with and without descriptions. A description requires at least version 24. The writer selects the highest minimum required by the entries. Earlier headers reject a `description` field.

`words` stores grammatical categories and morphemes, lexical entries and their senses and forms, patterns, and exceptions. `readings` stores authored words, phonological phrase inputs, and morpheme occurrences. Segment spans use half-open input offsets stored as `[lower, upper]`. The owning language supplies the variety ID. Features use explicit tags for known, unknown, and inapplicable values and for overt, zero, and unasserted realization. Ordered examples retain their authored order. Category value sets use sorted arrays.

`clauses` stores reusable relations, roles, and agreement constructions. A `clauseReadings` row stores a `readingID`, local clauses, phrase membership, events and participants, and optional overt word order. `writing` stores systems, spelling links, and the ordered `readingIDs` available to these links. Both sections resolve their reading IDs against the same variety's `readings`. Written text and unit order are stored as supplied. The file reuses the established typed variety relations, which can address an ID outside the file.

`LanguageConfiguration.load(from:)` retains the integrated entry. `Language.load(from:)` provides the `Language` value for callers working with phonology. Files store the supplied descriptions and readings. Realization traces and agreement outcomes are recomputed by the existing model APIs.

### Extensions to integrated descriptions

[Named grammatical rules and catalog usage](../lingvakit/grammar.md) require version 25. [Paradigms, cell selections, realization rules and exceptions, and derivations](../lingvakit/saved-morphology.md) require version 26.

In version 27, a prepared reading can store [whole-form claims](../lingvakit/saved-whole-forms.md) in `wholeForms`. A claim identifies a grammatical word and its ordered spoken positions. Each position includes the owning reading ID and a zero-based integer `wordIndex`. Clause interpretations and spelling links share those claims through their reading reference. An earlier header forbids the new field, including a null value. Without claims the writer preserves the previous minimum.

In version 28, [reusable sentence patterns](../lingvakit/saved-constructions.md) appear as `phrasePatterns` and `clausePatterns` on `description.clauses`. Each interpretation in `description.clauseReadings` stores its own `constructionSelections`, including the selected clause pattern IDs and assignments. Order and agreement results are recomputed. Entries without the new fields keep their earlier minimum version.

In version 29, [spelling evidence](../lingvakit/saved-spelling.md) appears in `description.writing.conventions` and `description.writing.alignments`. Each alignment targets direct speech or a word in a registered reading. Reading targets reuse the reading’s stored coverage. Check results are recomputed. Either field requires version 29, and entries without these fields retain their earlier minimum.

In version 30, [expression declarations](../lingvakit/saved-meanings.md) appear in `description.clauses.expressions`. Each interpretation in `description.clauseReadings` can carry `expressionUses` and `eventBindings`. The loader resolves references within the owning variety, interpretation and clause. Any of the three fields requires version 30. Entries without them retain their earlier minimum.

In version 31, each interpretation in `description.clauseReadings` can carry [`scopeBindings` and `speechActs`](../lingvakit/saved-scope-and-acts.md). A scope binding targets a local event with a bound predicate. A primary act targets a local clause. The language can also carry one optional descriptive `alias`, which can repeat across varieties. Each new field requires version 31. Entries without them retain their earlier minimum.

In version 32, [usage definitions and links](../lingvakit/saved-usage.md) appear as `usageRestrictions` and `usageRestrictionLinks` under `description.clauses`. Each interpretation in `description.clauseReadings` can carry `usageSelections` with the selected word, restriction and supplied context. Checks are recomputed on request. The new fields require version 32. Entries without them keep their earlier minimum.

In version 33, the optional [`familyHierarchy`](../lingvakit/saved-families.md) record belongs to the configuration root. Both single and multiple entries remain in `data`. The record retains family IDs, names, ordered parent links and explicit associations to flat labels. A full save keeps unused declarations. A split keeps the relevant mappings and all ancestor paths, including an explicit empty hierarchy for a selection of unassigned varieties. Configurations without the field keep their earlier minimum.

## Earlier sketch for later review

These snippets were exploratory. In particular, the shared `LinguisticUnit` collection and the identifiers proposed below are open for review and are not part of the implemented root.

### What might go in a language description

```swift
struct Language {
    let id: DescriptionID
    let scope: LanguageScope
    let units: [LinguisticUnit]
    let categories: [LinguisticCategory]
    let relationships: [UnitRelationship]
    let rules: [LinguisticRule]
    let examples: [LanguageExample]
}

struct LinguisticUnit {
    let id: UnitID
    let label: String
    let kind: Kind

    enum Kind {
        case phoneme
        case morpheme
        case lexeme
        case writtenForm(text: String)
    }
}
```

A description is a collection of the units and rules for a language or variety. An author can create one with an empty examples list. A `LinguisticUnit` represents something reusable, such as a morpheme or a dictionary entry. Its label is for people and can change. Its ID is how other records refer to it. `Kind` lists the first kinds of records the package can represent. It can grow with the fixtures. Categories such as a description’s parts of speech and grammatical values are data owned by that description. They do not all become Swift enum cases.

| Supporting type | What it holds |
| --- | --- |
| `LanguageScope` | A language name and optional variety or stage for this first draft. It describes coverage. It does not serve as the ID of the description. |
| `DescriptionID` | The identity of a particular description. Two descriptions can have the same scope and distinct identities. |
| `UnitID`, `CategoryID`, `RuleID`, `ExampleID` | Separate Swift value types. Each includes its owning description and a local key. Use these where a reference can leave its collection. |
| `LinguisticCategory`, `CategoryValueRef` | A scoped category defines its own named values. A value reference identifies the category and its local value key. A noun classification and a plural number value can be stored and referenced this way. |
| `OccurrenceID` | The owning `ExampleID` and a local key. Two examples can each have a local occurrence called `ya`, with different full IDs. |

Use ordinary Swift value types. Construct a description from lists through a validating initializer that can throw. Check duplicate keys before indexing, resolve references, and check that endpoint kinds match their relationship. Keep the validated data read-only from the outside so a caller cannot introduce a dangling reference by editing one list. Avoid deriving whole-record equality from IDs. Compare IDs explicitly when asking whether two records refer to the same thing.

## Relationships and examples

```swift
enum UnitRelationship: Equatable {
    case formOf(form: UnitID, lexeme: UnitID)
    case hasCategory(unit: UnitID, value: CategoryValueRef)
}

struct LanguageExample {
    let id: ExampleID
    let transcription: String?
    let citation: String?
    let occurrences: [ExampleOccurrence]
    let relationships: [ExampleRelationship]
}

struct ExampleOccurrence {
    let id: OccurrenceID
    let label: String
    let kind: Kind

    enum Kind {
        case morpheme
        case prefix
        case stem
        case grammaticalWord
        case phonologicalWord
    }
}

enum ExampleRelationship: Equatable {
    case occurrenceOf(OccurrenceID, unit: UnitID)
    case orderedParts(of: OccurrenceID, parts: [OccurrenceID])
    case prosodicHost(prefix: OccurrenceID, host: OccurrenceID)
}
```

`formOf` joins reusable units. `prosodicHost` records which phonological word a particular prefix attaches to in one example. Two occurrences can refer to the same morpheme and have different hosts. Keep occurrence relationships with their example. An owned `OccurrenceID` lets the validator reject a host from a different example even when the local key also exists in the current one. For the proposed hosting relation, require a prefix and a phonological word in the same example. A same-grammatical-word condition belongs to the Chintang rule or fixture, since that restriction need not apply to every language.

`orderedParts` records an explicit order for that group. It leaves space between parts and does not infer a complete tree. In the first Chintang test, the second stem identifies `ya` and `cept` as its parts. Keep the published segmented text as given. Precise text spans, timed media, and cross-representation alignment can be designed when needed. The optionals above leave examples usable without citations or a required text representation.

## Rules are stored descriptions

```swift
struct LinguisticRule {
    let id: RuleID
    let statement: RuleStatement
    let notes: [String]
    let exampleIDs: [ExampleID]
}

enum RuleStatement {
    case writtenSuffix(WrittenSuffixRule)
    case prosodicHosting(dependent: ExampleOccurrence.Kind, host: ExampleOccurrence.Kind)
}

struct WrittenSuffixRule {
    let appliesTo: CategoryValueRef
    let expresses: CategoryValueRef
    let cases: [SuffixCase]
}

struct SuffixCase: Equatable {
    let condition: Condition
    let suffix: String

    enum Condition: Equatable {
        case anyStem
        case stemEndsWith(String)
        case stemDoesNotEndWith(String)
    }
}
```

`writtenSuffix` is a small example of a domain-specific statement. For the toy plural, it refers to the noun category value, expresses the plural number value, and stores conditions on **written** stems. Rule A has one case, any stem takes `-s`. Rule B has two cases, a stem ending in `l` takes `-s`, and all other stems take `-en`. The two cases have disjoint conditions. This sketch assigns no precedence to the order in which cases are stored.

In the Chintang fixture, `prosodicHosting(dependent: .prefix, host: .phonologicalWord)` records the general statement about which kind of host a prefix selects. The particular `u-` attachments are `ExampleRelationship` values. Future rule variants can carry other domain-specific conditions and constraints. The proposal does not commit the grammar model to a universal condition language or a universal input-to-output pipeline.

Both toy rules may link to the same example and keep separate `RuleID`s. Notes can paraphrase one rule without adding a rule ID. This is a catalog of statements. Recording two rules does not choose between them, apply both, or claim that equal-looking rules are universally equivalent.

## Tests to write first

| Test | Expected evidence |
| --- | --- |
| **Authored language without examples** | A description with units and a rule validates with no examples or citations. |
| **Identity and reference checks** | Relabeling a unit preserves its ID. Units with the same label can have different IDs. Reject duplicate IDs, foreign owners, unresolved references, wrong endpoint kinds, and a rule that cites a missing example. |
| **Two rules and one example** | Keep two rule IDs that reference the same `tal → tals` example. Read back their different conditions and suffixes. Two phrasings attached as notes still belong to one rule. |
| **Independent Chintang fixture** | Both published examples have one grammatical word and four phonological words. Preserve their order and separate occurrences of the same morpheme. Verify the distinct hosts and the two separated stem parts in 50b. |
| **Invalid reference versus wrong linguistic answer** | An example 50a host supplied to example 50b fails construction even if the local keys match. A wrong host within 50b that has the right kind can pass construction. The source fixture fails because it asks for the published host. |

### Example XCTest sketches

These are proposed tests, with fixture builders that we would write before the model implementation. The fixture supplies inputs and handles to records. The test states the expected facts independently. The handwritten toy and transcribed Chintang fixtures need no external runtime.

```swift
func testOneExampleCanIllustrateTwoDifferentRules() throws {
    let fixture = try ToyPluralFixture.make()
    let rules = fixture.description.rules.filter {
        $0.exampleIDs.contains(fixture.talPlural)
    }

    XCTAssertEqual(Set(rules.map(\.id)), [fixture.ruleA, fixture.ruleB])
    XCTAssertEqual(try fixture.suffixCases(for: fixture.ruleA), [
        SuffixCase(condition: .anyStem, suffix: "s")
    ])
    XCTAssertEqual(try fixture.suffixCases(for: fixture.ruleB), [
        SuffixCase(condition: .stemEndsWith("l"), suffix: "s"),
        SuffixCase(condition: .stemDoesNotEndWith("l"), suffix: "en")
    ])
}

func testPublishedChintangHosts() throws {
    let fixture = try ChintangFixture.make()

    // The host contains ya in 50a and cept-e in 50b.
    XCTAssertEqual(fixture.hosts(of: fixture.u50a), [fixture.yaWord50a])
    XCTAssertEqual(fixture.hosts(of: fixture.u50b), [fixture.cepteWord50b])
}

func testCannotAttachToHostFromAnotherExample() throws {
    let fixture = try ChintangFixture.make()

    XCTAssertThrowsError(
        try fixture.replacingHost(of: fixture.u50b, with: fixture.yaWord50a)
    ) { error in
        XCTAssertEqual(
            error as? DescriptionValidationError,
            .crossExampleReference(from: fixture.u50b, to: fixture.yaWord50a)
        )
    }
}
```

The fixture builders name the occurrences by their documented forms and roles. The `hosts` helper reads the stored relationships. The expected IDs come from the source rather than those relationships. `replacingHost` changes one endpoint and rebuilds through the validating initializer with all other IDs intact. The error case shown is a proposed diagnostic for that test. When the grammar milestone adds evaluation, the independent expected outputs can assert that both rules give `tals`, and that A gives `bans` while B gives `banen`. The foundation tests only assert the stored rules and relationships. [Toy examples](foundation-diagrams.md#when-two-rules-fit-the-same-example) · [Chintang source expectations](core-linguistic-model.md#independent-check-on-chintang)

## Compatibility and scope

Add these types alongside the current package API if approved. Keep the existing `Phoneme`, `Phone`, and `Orthography.Rule` and `Index` tests. The draft `.phoneme` kind makes room for a described unit without changing legacy equality or deciding the open phoneme contract. Defer a serialization format, new dependencies, a general rule evaluator, rule conflict resolution, and app integration. Start with the two fixtures above before expanding the public API.
