# Word phonology

Use the word APIs to check an underlying segment sequence, supply or discover a syllabification, assign stress, and derive phones. A `Phonology` holds the inventory and the variety’s declarations. A `PhonologicalWord` is an array of `Syllable` values. A `PhonologicalForm` adds a local ID and may carry lexical tones and occurrence-specific phone exceptions.

The [runnable Swift example](examples/WordPhonology.swift) groups the calls below into six small profiles. Its English examples illustrate selected contexts, and its other profiles isolate particular model behaviors. Run the file as a Swift 6 executable linked against `LingvaKit`.

| To do this | Call |
| --- | --- |
| Check a supplied parse | `phonology.validate(phonologicalWord:)` |
| Find legal divisions of a flat sequence | `phonology.syllabifications(of:)` |
| Find the divisions selected by the variety’s preference | `phonology.preferredSyllabifications(of:)` |
| Check longer-range pairs and collect preference costs | `phonology.evaluatePhonotactics(of:roots:)` |
| Assign stress and inspect the regular feet | `phonology.analyzingStress(in:lexicalStress:)` |
| Realize an underlying word or stored form | `phonology.realize(phonologicalWord:)`, `phonology.realize(form:)`, or `language.realize(formID:)` |
| Get segment correspondence and prosody with the phones | `phonology.trace(phonologicalWord:)`, `phonology.trace(form:)`, or `language.trace(formID:)` |

## Inventory, classes and selectors

Use `Phoneme.ID` for underlying identity. IDs are local to the variety and may be descriptive labels such as `KIT`. Use `Phone` for the output transcription, such as `Phone("ɪ")`. Syllables refer to phonemes by ID. Every complete syllable has an onset, a nonempty nucleus and a coda, with the onset and coda allowed to be empty. A profile can license a consonantal nucleus.

`Phoneme.Test` compares an inventory property. Common tests include `.isVowel`, `.phonation(.voiceless)` and `.consonant(.primaryPlace(.alveolar))`. Consonant predicates can also inspect manner, aspiration, airstream, secondary articulation and the timing of a specified gesture. A place predicate matches any of the consonant’s declared simultaneous primary places. Vowel predicates select either the initial or final quality, with both ends selecting the same quality for a monophthong. Quantity, nasality and phonation have their own tests. A predicate for unspecified aspiration matches a phoneme whose inventory analysis explicitly records that value.

`PhonemeClass` gives a name to a conjunction of tests. Every test must hold for a member. An empty conjunction includes the whole inventory. The same `Phoneme.Match` type selects positions in syllable patterns, allophonic contexts, donor searches and sequence rules.

| Match | Meaning |
| --- | --- |
| `.id("KIT")` | Select that inventory ID. |
| `.feature(.isVowel)` | Apply the single property test to the occurrence. |
| `.memberOf("voiceless-stops")` | Apply the predicates in that named class. |

```swift
let stops = PhonemeClass(
    id: "voiceless-stops",
    predicates: [.consonant(.manner(.stop)), .phonation(.voiceless)]
)
```

## Contextual phones

Place ordinary rules in `Phonology.phonemeRules` under the target ID. Place class rules in `classRules` under the class ID and include its definition in `phonemeClasses`. A rule with an empty condition set always matches its target. Otherwise every condition must hold on the same target occurrence.

Use `.inConstituent(.coda)` to test the target’s position, `.firstInOnset` for the first member of an onset, and `.atWordEdge(.start)` or `.atWordEdge(.end)` for the outermost segments of the phonological word. An ordinary `.neighbour` condition examines the immediately previous or next segment. Its domain can be `.sameOnset`, `.sameSyllable` or `.samePhonologicalWord`. The last of these can cross a syllable boundary within the word. Use `.stress(.primary)`, `.stress(.secondary)` or `.stress(.unstressed)` for an exact match. `.inStressedSyllable` includes both grades of stress. An unannotated syllable leaves all three concrete grades possible.

In `contextualPhones()` a stressed onset-initial voiceless stop receives its aspirated output. The example inventory gives the class two members. A `byMember` table must identify exactly the class members in that inventory. A `fixed` output supplies the same phone for every member.

```swift
let aspiration = ClassAllophonicRule(
    conditions: [.firstInOnset, .inStressedSyllable],
    output: .byMember(["p": Phone("pʰ"), "t": Phone("tʰ")])
)
```

The class rule supplies [pʰ] at the start of *pin*. In *spin*, /p/ is the second member of the onset, and the per-phoneme fallback `elsewherePhones["p"]` supplies [p]. Fallbacks apply when every ordinary or variation rule for the target misses. Matching phoneme and class rules contribute together with equal priority.

An `AllophonicVariation` declares at least two distinct licensed phones for one context, such as released [p] and unreleased [p̚] at the end of *pip*. `SyllableRealization` stores a `PhoneRealization` value for each onset, nucleus and coda position.

| Result | How to read it |
| --- | --- |
| `.realized(phone)` | The context determines a single output. |
| `.variants(phones)` | The applicable declarations agree on the same licensed alternatives. |
| `.ambiguous(phones)` | Applicable declarations compete. Inspect the authored rules before treating the alternatives as licensed variation. |
| `.undetermined` | Compatible stress or context readings leave the result open. |
| `.unmapped` | No matching rule, fallback or other transcription supplies a phone for this occurrence. The underlying ID can still be valid. |

The phone arrays use deterministic phone-ID order. When all compatible readings are conflicts, `.ambiguous` can also report the shared subset if at least two competing phones survive in every reading. If different readings alternate between conflict and licensed variation, the result is `.undetermined`.

### Diagnose declarations

Use `phonology.authoringDiagnostics` when changing the inventory, patterns or rules. A conflict names the target and both authored declarations, including class provenance when applicable. It requires a single licensed context in which both can apply. The other diagnostics identify empty target classes, targets without licensed positions, unreachable ordinary rules, variation rules or feature changes, fallbacks whose contexts are fully covered, and unreachable slots in sequence patterns. Configuration and structural validation errors are reported separately by the relevant throwing APIs.

### Choose the input for realization

Pass `[syllable]` to `realize(phonologicalWord:)` when it is a complete one-syllable word. Pass the syllable directly to `realize(_:)` when its position in the word is unknown. A fragment may be medial or at a word edge. With hard word or juncture restrictions, the engine considers outside neighbours that fit with the whole fragment in a licensed word. A forbidden internal pair or lack of any licensed position can prevent realization. A named process stage, donor search or sequence rule requires a complete word and raises `CompletePhonologicalWordRequiredError` on a fragment.

The complete-word realization call works with the parse supplied by the caller. Call `validate(phonologicalWord:)` beforehand when phonotactic legality is required. The stored-form entry points validate the form and apply its phone exceptions. Use a form trace for lexical tone and stress correspondence. Word-level phone APIs can also reflect an open following phrase context. For connected-speech profiles, a `Language` lookup can report unresolved structure when an eligible stored successor could move or delete a visible segment. `Phonology` accepts a supplied form directly. Use a [complete phrase reading](phrase-phonology.md) to supply a concrete successor.

An exception targets a zero-based underlying segment position and names its expected phoneme. The example forces released [p] at position 2 in one record for *pip*. A separate form with the same underlying syllables can keep the general variation. Reusing the exceptional input in a sequence change carries its phone to each reused output. A deletion removes the occurrence, and an explicit replacement supplies its own phone. The exception changes the transcription while the underlying analysis, feature evidence and correspondence remain available.

```swift
let released = try PhonologicalForm(
    id: "pip-released", syllables: [pip],
    phoneExceptions: [2: .init(phonemeID: "p", phone: Phone("p"))]
)
```

## Validate and syllabify

In `syllablePatterns`, each declared constituent has a complete set of allowed sequences. Each sequence supplies one matcher per slot. The example below allows an empty onset, /t/, or /st/. A constituent set containing just `[[]]` requires that constituent to be empty. Leaving a constituent out permits any sequence of inventory phonemes in that constituent, subject to the nonempty nucleus required by the word model.

```swift
let patterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [
    .onset: [[], [.id("t")], [.id("s"), .id("t")]],
    .nucleus: [[.id("a")]],
    .coda: [[], [.id("s")]]
]
```

`ForbiddenJuncture` adds restrictions across constituent edges. A pair uses the last occurrence in the left constituent and the first occurrence in the right one. Empty constituents supply no pair. The kinds are `.onsetNucleus`, `.nucleusCoda` and `.codaOnset`. Only `.codaOnset` crosses between two consecutive syllables. Scope `.wordInitial` applies if the left syllable starts the word. Scope `.wordFinal` applies if the right syllable ends it. The default `.anywhere` considers every eligible juncture in the word.

In `syllabification()` the flat input `["a", "s", "t", "a"]` has two legal parses, /as.ta/ and /a.sta/. The `.maximalOnset` preference selects /a.sta/. A `.codaOnset` ban from /s/ to /t/ separately makes /as.ta/ illegal. Word validation first checks inventory references, then constituent patterns, junctures and longer-range word bans. A juncture error reports the right location with the left location and declaration index in its reason. `Syllable.validate(in:)` uses the fragment interpretation, so an edge-scoped restriction can still allow a licensed medial placement. Stored forms are checked when added to a language through its throwing initializer or when loaded.

```swift
let ids = ["a", "s", "t", "a"]
let legal = try phonology.syllabifications(of: ids)
let preferred = try phonology.preferredSyllabifications(of: ids)
```

Both calls give repeatable, lazy sequences. Empty input and unknown IDs throw errors. A known sequence with no legal parse produces zero results. All generated syllables start with unannotated stress. `.unranked` keeps all legal analyses. `.maximalOnset` compares parses with the same nucleus spans and favors the longest licensed onset in each gap. Analyses with other nucleus spans can still be preferred. Use `prefix(_:)` to inspect a bounded sample where permissive patterns produce many results.

### Longer-range restrictions and preferences

A `NonlocalPhonotacticRule` selects two endpoints with `Phoneme.Match`, sets their order to `.listed` or `.either`, and gives inclusive minimum and maximum intervening counts. Gap zero means adjacent in that rule’s domain. A `.word` rule counts every underlying segment. A `.root` rule counts only the positions supplied for that root. For example, `[0, 2]` supplies two adjacent radicals even with a vowel between them in the word. Root lists must be nonempty and strictly increasing. All positions must exist in the word and each position can belong to at most one supplied root.

The example declares a hard word ban at gap one and an additive root penalty of two at gap zero. The same endpoints in /bam/ match both. The result gives both underlying segment indices, the actual gap in the selected domain and the rule ID. For a root match it also gives the zero-based index of that root in the supplied lists.

```swift
let evaluation = try phonology.evaluatePhonotactics(of: ["b", "a", "m"], roots: [[0, 2]])
print(evaluation.violations.count, evaluation.totalPenalty)  // 1, 2
```

Pass `roots: nil` when a root analysis is unavailable. Pass `roots: []` for an explicit analysis with no roots. `evaluatedRootScope` distinguishes those calls. Ordinary word validation and syllabification enforce hard word rules. A hard violation raises `NonlocalPhonotacticError` with the two parsed locations when validating a word, or yields no parses when starting from a flat sequence. Root checks use the evaluation API with a supplied analysis. Keep the finite penalty total separate from categorical eligibility and use it to rank legal candidates. This API checks pair declarations, while `validate(phonologicalWord:)` also checks the structural parse.

## Weight, stress and lexical tone

`weight(of:)` checks a syllable fragment and uses the configured weight criterion. `.longVowel` recognizes long or overlong vowel quantity. `.longVowelOrCoda` also recognizes an occupied coda. The variety can instead use a primary stress rule with a weight-sensitive window and declare the exact coda matchers that count, optionally alongside vowel length. A vowel’s quality trajectory describes articulation. Quantity has a separate field. If weight depends on an unmarked vowel quantity, `ProsodyError` identifies the occurrence.

Stress assignment takes a validated word. Choose `.initial`, `.initialIfHeavyOtherwiseSecond(allowFinal:)`, `.fixed(edge:offset:)` or `.weightSensitive(edge:window:fallbackOffset:weight:)` according to the profile. A fixed rule counts a zero-based offset from the specified edge and uses the furthest available position in a short word. A weight-sensitive rule checks the available syllables in edge order, takes the first heavy syllable within the window, and otherwise uses its fallback offset. The available syllables also bound that offset. A weight-sensitive rule supplies its own weight criterion.

`lexicalStress: .preserve` retains a single authored primary as the anchor and keeps annotated secondary or unstressed values. Multiple primaries or an incompatible annotation at the selected primary give a located error. `.replace` derives stress afresh. With `alternatingSecondaryStress` enabled, regular secondary stress falls at every other syllable to the left of the primary, and the result includes pairs headed at the primary and alternate positions where a pair fits. A final primary can anchor the alternation without forming a binary pair.

```swift
let stress = try phonology.analyzingStress(in: input, lexicalStress: .replace)
let assignedWord = stress.word
let feet = stress.feet.map(\.syllables)
```

In `stressAndTone()` the six-syllable word has primary stress at zero-based index 4. The feet are `0..<2`, `2..<4` and `4..<6`. Use `assigningStress(to:lexicalStress:)` if only the annotated word is needed. Pass that result to realization explicitly. Realization reads the supplied stress and treats unannotated stress as open.

`MoraicAnalysis` declares one, two or three moras per listed nucleus ID and one for every occurrence of a listed coda ID. Onsets contribute zero in this underlying analysis. Weight for stress and mora count are independent declarations. `moras(in:at:)` returns the ordered moras of the addressed syllable. Each records its zero-based `MoraAddress` and the position and constituent of the segment that supports it. Requesting unresolved mora counts can raise a located error.

Store lexical tone on `PhonologicalForm` as `syllableTones` or `moraTones`. Include each used tone ID in `Phonology.toneIDs`. `.specified("H")` records a tone category, `.toneless` records an explicit absence, and an omitted entry leaves the annotation unknown. A form may use both tiers on different syllables. Its declaration assigns at most one tier to each syllable. In the example the first syllable has L and the long vowel in syllable 4 carries H on its first mora and explicit tonelessness on its second. A word trace projects those annotations and exposes the final mora links.

## Feature changes and ordered stages

A `SurfaceProfile` describes changes to an occurrence’s surface features and lets the engine transcribe the result. Attach it to the target’s ID in `surfaceProfiles`. Each target uses either a surface profile or an effective fixed-phone or variation rule set. Feature-changing rules can set or copy nasality, quantity or the full set of consonant primary places. A primary-place copy preserves features such as the target’s manner, secondary articulation and gesture timing.

A copy can use an adjacent donor, selected by `AllophonicRule.Neighbour`, or use the trigger found by a `SegmentSearch`. The search starts one segment away in the declared direction and domain. An explicit blocker ends the search. Otherwise the first eligible segment is selected, a transparent segment is skipped, or an unclassified segment stops the search. Reaching the edge or failing to find a donor suppresses the searched rule. A selected donor whose required property is unspecified yields a located error.

```swift
let donor = SegmentSearch(
    direction: .next, domain: .samePhonologicalWord, eligible: .feature(.isVowel),
    transparent: [.id("t")], blockers: []
)
let copy = AllophonicRule.FeatureChange(
    conditions: [], stageID: "harmony", trigger: donor, operation: .copyFromTrigger(.nasality)
)
```

Unassigned feature rules run together in the initial pass. Named stages run in `processStages` order over the complete word, with every rule in a stage reading the same snapshot. `.underlying` reads inventory descriptions. `.previousStage` reads the accumulated features after the previous pass, including changes relevant to class tests, search eligibility and donor values. A fixed-phone donor supplies its underlying feature description to this mechanism. Equal writes coalesce. Writes to independent features combine, and incompatible writes to one feature in the same pass produce an error.

In `orderedFeatureChanges()` an early stage nasalizes the stressed /i/. The next stage reads that change and copies nasality to /a/ across transparent /t/. The resulting [ã] has a trace entry at target segment 0 with donor segment 2. `WordRealizationTrace.Change` also identifies the stage, authored rule and trigger index where applicable. `guaranteedChanges` holds evidence shared by every compatible stress reading. `possibleChanges` holds the additional evidence from some readings.

The built-in transcription table covers selected simple vowels and nasal stops. Its vowel qualities are open front unrounded, close front unrounded and close back rounded, with unmarked tongue root and explicit nasality. Nasal stops require unaspirated pulmonic egressive airflow and a single bilabial, labiodental, alveolar or velar place, with no secondary articulation or gesture timing. Both types require modal phonation and short or long quantity. A transcription override can supply a phone outside the built-in table by matching the final values of every feature the target profile can write.

A definite failed copy, conflicting write or unsupported transcription throws `SurfaceRealizationError` with the target ID and underlying segment position. Where missing context changes the outcome, a realization can remain `.undetermined`.

## Sequence changes and alignment

Use `SequenceRule` to delete, insert, replace, copy or relocate segment occurrences. Its input pattern is nonempty and contiguous, and `atStart` and `atEnd` restrict its word position. Every rule matches against the same underlying word. Disjoint matches apply once and overlapping matches raise an error. Reused input material carries its phone from the word realization. An explicit `.phone` output supplies a transcription with zero or more source offsets. Output placement selects an existing slot, a constituent in an existing syllable, or a constituent in a locally named new syllable. Output order governs the surface order, and any surviving syllable must have a nucleus. The completed sequence supplies the final word-level segment snapshot.

In `sequenceChanges()` the final /mp/ pattern emits its first input in the original slot, so the final /p/ has no surface descendant. Material, placement and mora offsets inside the rule are relative to the beginning of that match.

```swift
let finalMP = try SequenceRule(
    id: "final-mp", pattern: [.id("m"), .id("p")], atEnd: true,
    output: [.init(material: .input(0), placement: .input(0), moras: .inherit(0))]
)
```

Read `trace.alignment.inputOutputs` and `outputSources` to follow occurrences in either direction. Each word’s segments flatten in syllable order and within each syllable in onset, nucleus, coda order. An empty input row records deletion. An empty output row records insertion. A repeated input can have multiple output destinations, and a replacement can cite multiple input sources. `applications` records the rule IDs and matched input and output ranges. `syllableSources` records the source index of each surface syllable or `nil` for a new syllable. Feature-change target and donor indices still refer to the underlying word.

In the example `/amp/` has `inputOutputs == [[0], [1], []]` and `outputSources == [[0], [1]]`. A rule can explicitly assign the moras on an output using ordered new and source mora entries, or inherit the moras of an input segment. `trace.prosody` supplies that correspondence for sequence-aware word traces or stored-form traces. It projects syllable tone and stress through source syllables and mora tone through mora links. The unresolved tone fields retain original addresses for deleted syllable tones and mora tones with zero or several destinations. If a surviving syllable tone overlaps a projected mora tone, the syllable tone stays on that syllable and the mora annotation stays unresolved.

The [Swift model reference](../project/swift-model-proposal.md#reusable-phoneme-classes-in-version-5) records configuration fields and the acceptance cases behind these declarations.
