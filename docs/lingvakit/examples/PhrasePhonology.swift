import LingvaKit

// These forms and rules illustrate the API with a small synthetic variety.
func vowel() -> Phoneme {
    let quality = Vowel.Quality(height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked)
    return Phoneme(id: "a", kind: .vowel(Vowel(initialQuality: quality)), phonation: .modal, nasality: .oral,
                   quantity: .unmarked)
}

func stop(_ id: String, place: Consonant.PlaceOfArticulation, phonation: Phoneme.Phonation) -> Phoneme {
    let consonant = Consonant(manner: .stop, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unaspirated)
    return Phoneme(id: id, kind: .consonant(consonant), phonation: phonation, nasality: .oral, quantity: .unmarked)
}

func form(
    _ id: String, onset: [Phoneme.ID] = [], coda: [Phoneme.ID] = [],
    syllableTones: [Int: PhonologicalForm.Tone] = [:], moraTones: [MoraAddress: PhonologicalForm.Tone] = [:]
) throws -> PhonologicalForm {
    let syllable = try Syllable(coda: coda, nucleus: ["a"], onset: onset, stress: .unstressed)
    return try PhonologicalForm(id: id, syllables: [syllable], syllableTones: syllableTones, moraTones: moraTones)
}

func makeLanguage() throws -> Language {
    let phonemes = [
        vowel(),
        stop("b", place: .bilabial, phonation: .modal),
        stop("k", place: .velar, phonation: .voiceless),
        stop("t", place: .alveolar, phonation: .voiceless)
    ]
    let vocabulary = try [
        form("ak", coda: ["k"]),
        form("at", coda: ["t"], moraTones: [
            .init(syllableIndex: 0, moraIndex: 0): .specified("H"),
            .init(syllableIndex: 0, moraIndex: 1): .specified("L")
        ]),
        form("ba", onset: ["b"]),
        form("ta", onset: ["t"], syllableTones: [0: .specified("T3")]),
        form("vowel", syllableTones: [0: .toneless])
    ]
    let voicing = try PhrasePhonology.VoicingAssimilation(
        pairs: [.init(voiced: Phone("d"), voiceless: Phone("t"))],
        voicedDonors: [Phone("b")], voicelessDonors: [Phone("t")]
    )
    let move = try ConnectedSpeechRule(
        id: "move-t", edit: .moveCoda(Phone("t")), preceding: .only(["at"]), following: .only(["vowel"])
    )
    let insert = try ConnectedSpeechRule(
        id: "insert-z", edit: .insertOnset(Phone("z")), preceding: .only(["ak"]), following: .only(["vowel"])
    )
    let elide = try ConnectedSpeechRule(
        id: "elide-a", edit: .elideNucleus(Phone("a")), preceding: .only(["ta"]), following: .only(["vowel"])
    )
    let profile = try PhrasePhonology(
        accentLabels: ["H*"], boundaryLabels: ["L%"],
        segmentRules: [.init(target: Phone("k"), following: Phone("t"), output: Phone("ɡ"))],
        toneRules: [.init(target: "T3", following: "T3", output: "S")],
        scopedSegmentRules: [.init(level: "AP", target: Phone("t"), preceding: Phone("k"), output: Phone("tʰ"))],
        voicingAssimilation: voicing,
        connectedSpeechRules: [move, insert, elide]
    )
    let phonology = try Phonology(
        phonemeRules: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, [.init(conditions: [], output: Phone($0.id))]) }),
        phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }),
        toneIDs: ["H", "L", "T3", "S"], moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: ["t"]),
        phrasePhonology: profile
    )
    let grouped = try PhonologicalPhrase(
        id: "grouped", forms: ["ak", "ta"], boundaries: [.word],
        intonation: [.init(label: "H*", anchor: .syllable(word: 1, syllable: 0)),
                     .init(label: "L%", anchor: .prosodicEdge(level: "IP", index: 2))],
        phrasing: [.init(id: "AP", breaks: []), .init(id: "IP", breaks: [])]
    )
    return try Language(
        id: "phrase-demo", name: "Synthetic phrase demonstration",
        phonologicalForms: Dictionary(uniqueKeysWithValues: vocabulary.map { ($0.id, $0) }),
        phonologicalPhrases: [grouped.id: grouped], phonology: phonology
    )
}

func checkPhones(in language: Language) throws {
    let grouped = try language.trace(phraseID: "grouped")
    precondition(grouped.wordTraces[0].syllables[0].coda == [.realized(Phone("k"))])
    precondition(grouped.syllables[0][0].coda == [.realized(Phone("ɡ"))])
    precondition(grouped.syllables[1][0].onset == [.realized(Phone("tʰ"))])
    precondition(grouped.prosody.intonation[0].surfaceAnchor == .syllable(word: 1, syllable: 0))

    let split = try PhonologicalPhrase(
        id: "split", forms: ["ak", "ta"], boundaries: [.word],
        phrasing: [.init(id: "AP", breaks: [1]), .init(id: "IP", breaks: [])]
    )
    let splitPhones = try language.realize(phrase: split)
    precondition(splitPhones[0][0].coda == [.realized(Phone("ɡ"))])
    precondition(splitPhones[1][0].onset == [.realized(Phone("t"))])

    let beforeVoicedOnset = try PhonologicalPhrase(id: "voicing", forms: ["at", "ba"], boundaries: [.word])
    let voiced = try language.realize(phrase: beforeVoicedOnset)
    precondition(voiced[0][0].coda == [.realized(Phone("d"))])
    print("Phrasing, exact rules and voice assimilation verified.")
}

func checkConnectedSpeech(in language: Language) throws {
    let phrase = try PhonologicalPhrase(id: "move", forms: ["at", "vowel"], boundaries: [.word])
    let trace = try language.trace(phrase: phrase)
    precondition(trace.syllables[0][0].coda.isEmpty)
    precondition(trace.syllables[1][0].onset == [.realized(Phone("t"))])
    precondition(trace.connectedSpeechAlignment?.origins[1][0] == .wordOutput(.init(word: 0, segment: 1)))

    let priorTargets = trace.prosodyBeforeConnectedSpeech?.toneTrace?.realized.flatMap(\.targets).map(\.toneID)
    let finalTargets = trace.prosody.toneTrace?.realized.flatMap(\.targets).map(\.toneID)
    precondition(priorTargets == ["H", "L"])
    precondition(finalTargets == ["H"])

    let insertion = try PhonologicalPhrase(id: "insert", forms: ["ak", "vowel"], boundaries: [.word])
    let inserted = try language.trace(phrase: insertion)
    precondition(inserted.syllables[1][0].onset == [.realized(Phone("z"))])
    precondition(inserted.connectedSpeechAlignment?.origins[1][0] == .inserted(ruleID: "insert-z", afterWord: 0))

    let elision = try PhonologicalPhrase(
        id: "elide", forms: ["ta", "vowel"], boundaries: [.word],
        intonation: [.init(label: "H*", anchor: .syllable(word: 0, syllable: 0))]
    )
    let elided = try language.trace(phrase: elision)
    precondition(elided.syllables[0].isEmpty)
    precondition(elided.syllables[1][0].onset == [.realized(Phone("t"))])
    precondition(elided.connectedSpeechAlignment?.origins[1][0] == .wordOutput(.init(word: 0, segment: 0)))
    precondition(elided.prosody.intonation[0].surfaceAnchor == nil)

    let closed = try PhonologicalPhrase(id: "citation", forms: ["at"], boundaries: [])
    let citation = try language.realize(phrase: closed)
    precondition(citation[0][0].coda == [.realized(Phone("t"))])
    do {
        _ = try language.realize(formID: "at")
        preconditionFailure("An eligible stored follower leaves the open shape unresolved.")
    } catch ConnectedSpeechError.unresolved(boundary: 1, ruleID: "move-t") {
        print("Structural edits, mora projection and the open boundary verified.")
    }
}

func checkTones(in language: Language) throws {
    let host = PhraseToneAnalysis.Bearer.syllable(word: 0, syllable: 0)
    let analysis = PhraseToneAnalysis(
        occurrences: [
            .init(id: "lexical-H", toneID: "H", source: .lexical, bearers: [host]),
            .init(id: "suffix-H", toneID: "H", source: .grammatical, bearers: []),
            .init(id: "suffix-L", toneID: "L", source: .grammatical, bearers: [])
        ],
        dockings: [.init(word: 0, occurrenceIDs: ["suffix-H", "suffix-L"], mode: .appendCoalescing)]
    )
    let docked = try PhonologicalPhrase(id: "dock", forms: ["ta"], boundaries: [], toneAnalysis: analysis)
    let dockingTrace = try language.trace(phrase: docked)
    let targets = dockingTrace.prosody.toneTrace?.realized.first?.targets
    precondition(targets == [
        .init(toneID: "H", occurrenceIDs: ["lexical-H", "suffix-H"]),
        .init(toneID: "L", occurrenceIDs: ["suffix-L"])
    ])

    let cycles = try PhonologicalPhrase(
        id: "cycles", forms: ["ta", "ta", "ta"], boundaries: [.word, .word],
        phrasing: [.init(id: "group", breaks: [2]), .init(id: "phrase", breaks: [])],
        toneAnalysis: .init(sandhiCycles: ["group", "phrase"])
    )
    let cycled = try language.trace(phrase: cycles)
    precondition(cycled.prosody.tones == [[.specified("S")], [.specified("S")], [.specified("T3")]])
    print("Tone docking, coalescence and cyclic sandhi verified.")
}

@main
struct PhrasePhonologyExample {
    static func main() throws {
        let language = try makeLanguage()
        try checkPhones(in: language)
        try checkConnectedSpeech(in: language)
        try checkTones(in: language)
    }
}
