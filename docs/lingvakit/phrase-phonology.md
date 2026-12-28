# Phrase phonology

A `PhonologicalPhrase` describes one reading of forms from a language. Supply the form occurrences, the junctures between them, and any grouping, tone, or intonation information used by the reading. Put reusable rules and labels in the language's `Phonology.phrasePhonology` profile.

[The executable example](examples/PhrasePhonology.swift) builds a small synthetic variety and checks the phone, prosody, and alignment results shown here. [Run the examples](README.md#run-the-examples)

## Create and realize a reading

Store each `PhonologicalForm` in `Language.phonologicalForms` under its ID. Construct a phrase with at least one form ID and one `Boundary` per adjacent pair. Repeating an ID creates a new occurrence of that form. A boundary of `.word` permits cross-word processes when their conditions match. A `.prosodicBreak` blocks them. A word wholly deleted by a word-level rule retains its position and blocks the two adjacent junctures.

```swift
let phrase = try PhonologicalPhrase(
    id: "move",
    forms: ["at", "vowel"],
    boundaries: [.word]
)
let phones = try language.realize(phrase: phrase)
let trace = try language.trace(phrase: phrase)
```

| Call | Result |
| --- | --- |
| `realize(phrase:openRight:)` | Final phones grouped by word occurrence and surface syllable. |
| `trace(phrase:openRight:)` | The same final phones, word-local evidence, final prosody, and any connected-speech alignment. |
| `realize(phraseID:openRight:)`, `trace(phraseID:openRight:)` | Look up a reading in `Language.phonologicalPhrases` and use the same pipeline. |
| `realize(analyzedPhrase:openRight:)`, `trace(analyzedPhrase:openRight:)` | Use supplied morpheme spans and grammatical affiliations during word realization. The analyzed trace adds the grammatical applications. |

Use `PhonologicalPhrase.validateReading(forms:phonology:)` to check a candidate against its owning form inventory and phonology. Language construction and phrase realization also resolve the form IDs and check intonation labels, tone IDs, and input addresses. For morpheme spans and pronunciation from a supplied grammatical reading, see [Grammatical descriptions](grammar.md#validate-and-inspect-pronunciation).

The phrase first realizes each word, including its catalogued phonetic exceptions and any supplied grammatical analysis. Phrase phone rules read one word-local snapshot. Phrase tone processes use projected tone associations. Connected-speech rules select structural edits from the resulting phones, then project prosody onto the edited output. `trace.wordTraces` exposes the evidence at the end of word realization.

## Group words and anchor intonation

A `ProsodicTier` names a grouping level and lists its interior breaks. Each break is the zero-based index of the word immediately after it. In a three-word reading, a break at 2 groups the first two words and separates the third. The outer edges at 0 and the word count are implicit. Supply named tiers from finest to broadest. Every broader break must also be a finer break. A tier with an empty break set groups all words at that level.

```swift
let split = try PhonologicalPhrase(
    id: "split",
    forms: ["ak", "ta"],
    boundaries: [.word],
    intonation: [
        .init(label: "H*", anchor: .syllable(word: 1, syllable: 0)),
        .init(label: "L%", anchor: .prosodicEdge(level: "AP", index: 1))
    ],
    phrasing: [
        .init(id: "AP", breaks: [1]),
        .init(id: "IP", breaks: [])
    ]
)
```

Here the words share a group at `IP`. A process scoped to `AP` sees a break before the second word. The ordinary `.word` juncture still permits unscoped processes.

| Anchor | Where it points |
| --- | --- |
| `.syllable(word:syllable:)` | A word occurrence and the zero-based syllable index in the authored form. Declare its label in `PhrasePhonology.accentLabels`. |
| `.boundary(index)` | An outer edge or an interior juncture declared `.prosodicBreak`. Declare its label in `boundaryLabels`. |
| `.prosodicEdge(level:index:)` | An outer or authored interior edge on the named tier. Declare its label in `boundaryLabels`. |

`trace.prosody.intonation` retains each authored event as `source`. Its `surfaceAnchor` follows a surviving syllable to its output position. A deleted syllable leaves the event with a nil surface anchor. Boundary events stay at the authored junctures. Labels and associations are categorical annotations. They can accompany tonal or non-tonal forms.

## Change phones across a juncture

| Declaration in `PhrasePhonology` | Read and write |
| --- | --- |
| `SegmentRule(target:following:output:)` in `segmentRules` | Read the final phone of the preceding word and the initial phone of the following word. Replace the preceding phone on an exact match. |
| `ScopedSegmentRule(level:target:preceding:output:)` in `scopedSegmentRules` | Read the same pair within one group of the named tier. Replace the following word's initial phone on an exact match. |
| `VoicingAssimilation` in `voicingAssimilation` | Read the first phone of the following onset. Use its declared voicing to select the corresponding pair member for the preceding word's final coda phone. |

These rules preserve the number and placement of phone slots. They read the same pre-phrase phones, so their outputs can combine without feeding another phrase rule. When writes from opposite directions prescribe competing phones at one slot, the trace can report `.ambiguous`. Licensed phone alternatives use `.variants`. An omitted tier leaves grouping open. The engine retains results shared by compatible readings and reports `.undetermined` when the available readings disagree without a common reported result.

In the example, `ak` ends in [k] and `ta` begins in [t]. An exact rule writes [ɡ] to the left. A scoped rule reads [k] and writes [tʰ] to the right in a shared `AP` group. With the split grouping above, the left still ends in [ɡ] and the right begins in [t].

For voicing, declare the actual phone transcriptions and the phones that act as donors. The three donor sets are disjoint. A phone belongs to at most one pair. Use pair members that differ in voicing and preserve the features relevant to your analysis.

```swift
let voicing = try PhrasePhonology.VoicingAssimilation(
    pairs: [.init(voiced: Phone("d"), voiceless: Phone("t"))],
    voicedDonors: [Phone("b")],
    voicelessDonors: [Phone("t")],
    unspecifiedDonors: []
)
```

With this profile, `at` before `ba` ends in [d]. A vowel-initial following word supplies no onset donor to voicing assimilation. A realized phone outside the donor classes supplies no voicing change. An unspecified donor can license either member of a pair. An applicable exact rule takes precedence for its concrete target and following phone, even when it writes the original phone.

## Choose a right-edge reading

Phrase calls default to `openRight: false`. Use a complete singleton phrase when you need a citation pronunciation with a known right boundary. Passing `openRight: true` leaves the following context open after the last visible word. Processing at earlier junctures still uses the supplied context. A consequential phone or tone rule can make output at the open edge undetermined. A boundary event at that right edge and an authored cyclic sandhi plan both require a closed reading.

`Language.realize(formID:)` and `Language.trace(formID:)` treat stored forms as open on the right. For structural edits, an open edge checks possible continuations from the language's stored forms. A continuation must satisfy the following-form selector, supply an empty receiving onset after word realization, and jointly support the preceding phone guard. A possible move or elision can therefore raise `ConnectedSpeechError.unresolved`. An insertion in a hypothetical next word leaves the visible structure determinate. Lower-level `Phonology.realize(form:)` and `trace(form:)` work from the supplied form and phonology, with the phone-only open-edge treatment.

The sample's complete singleton `at` retains [t]. Its stored-form call raises an unresolved structural edit because `vowel` is a possible follower that can receive [t]. An explicit two-word reading lets the caller inspect the applied move.

## Work with lexical and derived tones

Word forms can supply lexical tones through `syllableTones` or `moraTones`. Each specified category names an ID from `Phonology.toneIDs`. An explicit `.toneless` value asserts the absence of a category. A missing dictionary entry leaves the bearer unannotated. A mora address selects a mora occurrence in an authored syllable using the variety's moraic analysis.

Use `trace.wordTraces[word].prosody` for word-local syllable and mora evidence. Its `syllableTones` and `moraTones` use word-local output coordinates. `unresolvedSyllableTones` and `unresolvedMoraTones` preserve input annotations whose projection could not produce a unique eligible bearer. For example, a copied input mora can have two outputs, or a destination mora can overlap a syllable tone.

Use `trace.prosody.tones` for final syllable categories, grouped by word occurrence. `.specified(id)` and `.toneless` report known values. `.unannotated` also covers a bearer whose available evidence is an ordered contour or mora-level tone. `.undetermined` reports a consequential missing lexical or following context. Use the detailed `toneTrace` when you need ordered targets, alternatives, or provenance.

A plain `PhrasePhonology.ToneRule(target:following:output:)` reads a syllable-level category on the last syllable of one word and the first syllable of the next. It applies at active word junctures from one common snapshot. A known toneless following syllable blocks a categorical match. A possible missing donor category can make the preceding result undetermined. An inserted syllable or a source with its own mora annotation supplies no missing syllable category for this purpose.

### Author occurrences and dock floating tones

Set `PhonologicalPhrase.toneAnalysis` to a `PhraseToneAnalysis` when the reading needs to identify tonal events and their associations. Each `Occurrence` has a reading-local ID, a declared tone ID, a `.lexical` or `.grammatical` source, and initial bearer addresses. An empty bearer list makes the event floating. One occurrence can link to several syllables or moras. Several occurrences at one bearer produce ordered targets in occurrence order.

`tonelessBearers` records explicit absences. At the same address, authored tone targets take precedence over a legacy pitched category. A pitched assertion and an explicit toneless assertion at that address are incompatible. Syllable and mora addresses remain distinct. A projected syllable annotation blocks overlapping mora associations at its destination. An authored mora link needs one eligible destination. Its original association remains visible in `analysis` if it cannot project.

```swift
let host = PhraseToneAnalysis.Bearer.syllable(word: 0, syllable: 0)
let analysis = PhraseToneAnalysis(
    occurrences: [
        .init(id: "lexical-H", toneID: "H", source: .lexical, bearers: [host]),
        .init(id: "suffix-H", toneID: "H", source: .grammatical, bearers: []),
        .init(id: "suffix-L", toneID: "L", source: .grammatical, bearers: [])
    ],
    dockings: [.init(word: 0, occurrenceIDs: ["suffix-H", "suffix-L"], mode: .appendCoalescing)]
)
let phrase = try PhonologicalPhrase(id: "dock", forms: ["ta"], boundaries: [], toneAnalysis: analysis)
let targets = try language.trace(phrase: phrase).prosody.toneTrace?.realized.first?.targets
```

Docking targets the final surviving source syllable of the selected word. If the word has no such syllable, the events stay floating. A declaration references floating grammatical occurrence IDs in the order they are to dock. `.replace` removes the target sequence at that host. `.append` adds to the sequence, and `.appendCoalescing` merges adjacent identical targets as they are appended. Here H from the form and H from the suffix coalesce, preserving both occurrence IDs on one H target. L follows it as a separate target.

A known toneless host can receive a tone. An append to an unannotated host records an incomplete contour. `incompleteBearers` identifies such hosts and `realized` shows their known suffix targets when those targets agree across readings. `undetermined` holds alternative final categories or appended targets when outcomes differ, each with its origin IDs. A later replacement at the host establishes a complete sequence. `projected` contains surface associations before docking or sandhi, and `analysis` retains the authored links and floating occurrences.

### Apply cyclic sandhi

Pass supplied tier IDs to `PhraseToneAnalysis.sandhiCycles` in fine-to-broad order. Each cycle reads adjacent eligible syllables inside its own groups, including adjacency within a word. It writes changes simultaneously. The next cycle reads the resulting categories. Hard breaks and empty intervening words stop the process. A truly missing tone can take different compatible values, but each reading uses the same initial choice across its cycles.

```swift
let reading = try PhonologicalPhrase(
    id: "cycles",
    forms: ["ta", "ta", "ta"],
    boundaries: [.word, .word],
    phrasing: [.init(id: "group", breaks: [2]), .init(id: "phrase", breaks: [])],
    toneAnalysis: .init(sandhiCycles: ["group", "phrase"])
)
let tones = try language.trace(phrase: reading).prosody.tones
```

The example profile changes `T3` to `S` before `T3`. The first cycle transforms `T3 T3 | T3` into `S T3 | T3`. The broader cycle transforms the middle syllable, yielding `S S T3`. The repeated form contributes three separately addressable syllables. When `sandhiCycles` is empty, the profile uses its ordinary single pass at word junctures.

## Edit connected-speech structure

Add `ConnectedSpeechRule` declarations to `PhrasePhonology.connectedSpeechRules`. Each declaration has a stable rule ID, an edit, preceding and following form selectors, and an optional phrasing level. Use `.any`, `.only(ids)`, or `.excluding(ids)` for either selector. The sets refer to stored form IDs. Use those IDs to distinguish lexical licensing even when two words begin with the same surface phone. A named level limits the edit to an ordinary juncture within one group.

| Edit | Eligibility and outcome |
| --- | --- |
| `.moveCoda(Phone("t"))` | If the left final coda ends in the guarded phone, move that single slot into the right initial onset. Pass `nil` for a guard that accepts any final coda slot. |
| `.insertOnset(Phone("z"))` | Insert a latent phone into the right initial onset when the left and right lexical selectors permit it. The inserted slot carries the rule and licensing word as provenance. |
| `.elideNucleus(Phone("ə"))` | Delete the left final syllable when its nucleus is one matching phone and the coda is empty. Transfer its entire onset to the right initial onset. |

All three edits require an empty right onset. They work from the same post-phone-rule snapshot. New onsets and elisions take effect together after selection. An exact structural guard checks compatible phone outcomes before the public phone summary, so a determinate shape can coexist with uncertainty about a moved phone.

`ConnectedSpeechError.ambiguous` reports differing eligible readings, such as a relevant omitted tier or a guard that matches some compatible phones. `.unresolved` reports missing evidence that could permit a structural change. `.conflicting` reports competing edits at one juncture or an edit that deletes a syllable receiving an onset. Errors identify the boundary index and rule IDs. A conflicting reading fails as a whole.

### Follow segment and prosodic provenance

In the example, `at` followed by `vowel` moves [t] into the second word's onset. `trace.syllables` groups the output by surface host, so the first word has an empty coda and the second word has [t] in its onset. A word that becomes empty after elision keeps its position in that outer array.

The same sample uses `ak` followed by `vowel` for latent [z] insertion. With `ta` followed by `vowel`, elision transfers the left [t], leaves word occurrence 0 empty, and displaces its authored accent.

Read `trace.connectedSpeechAlignment` when an edit applies.

- `applications` lists the applied rule IDs and boundaries. A boundary index designates the following word.
- `origins[word][segment]` gives the origin of a final phone slot. Within a word, slots are flattened in onset, nucleus, and coda order. `.wordOutput(address)` identifies a word-local segment slot. `.inserted(ruleID:afterWord:)` identifies the rule and the preceding word occurrence.
- `syllableSources[word][syllable]` maps a final syllable index to its word-local source syllable.

For a `.wordOutput(address)`, recover underlying segment indices through `trace.wordTraces[address.word].alignment.outputSources[address.segment]`. This composes the phrase edit with word-local sequence alignment. The example's transferred [t] in word 1 originates at word 0, segment 1.

Read `prosodyBeforeConnectedSpeech` alongside final `prosody` to inspect displacement. Elision keeps a deleted syllable's accent in the event list with a nil surface anchor, and the deleted syllable drops out of the final tone tier. When a coda moves into an onset, its mora is lost and surviving moras retain their tone associations with adjusted addresses. The moved coda's lexical mora evidence remains in the pre-edit view. This also applies when the phrase has lexical mora annotations and supplies no `toneAnalysis`.

## Store the profile and readings

Use `Language.save(to:)` or `LanguageConfiguration` to persist a variety. Store reusable declarations on `Phonology.phrasePhonology` and reusable readings in `Language.phonologicalPhrases`. The writer selects the supported schema required by the stored model. Flat phrase profiles start at schema 15. Named tiers and scoped phone rules require 19, categorical cross-word voicing requires 20, explicit tone occurrences and cycles require 21, and connected-speech rules require 23. See the [schema and model record](../project/swift-model-proposal.md#phrase-phonology-in-version-15).
