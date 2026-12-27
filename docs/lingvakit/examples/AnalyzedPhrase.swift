import LingvaKit

@main
struct AnalyzedPhraseExample {
    static func main() throws {
        try demonstrateWelshMutation()
        try demonstrateAlignment()
    }
}

typealias Application = AnalyzedPhraseRealizationTrace.Application
typealias Address = AnalyzedPhraseRealizationTrace.Address

func consonant(
    _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation
) -> Phoneme {
    let features = Consonant(manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unaspirated)
    return Phoneme(id: id, kind: .consonant(features), phonation: .voiceless, nasality: .oral, quantity: .short)
}

func vowel(_ id: String, height: Vowel.Height) -> Phoneme {
    let quality = Vowel.Quality(height: height, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    return Phoneme(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: .short)
}

func makeLanguage(
    id: String, forms: [PhonologicalForm], grammar: [GrammaticalPhoneRule], sequence: [SequenceRule] = [],
    phraseProfile: PhrasePhonology? = nil
) throws -> Language {
    let inventory = [vowel("a", height: .open), vowel("i", height: .close),
                     consonant("k", manner: .stop, place: .velar), consonant("θ", manner: .fricative, place: .dental)]
    let phonemes = Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) })
    let defaultPhones = phonemes.mapValues { Set([AllophonicRule(conditions: [], output: Phone($0.id))]) }
    let phonology = try Phonology(
        phonemeRules: defaultPhones, phonemes: phonemes, sequenceRules: sequence, phrasePhonology: phraseProfile, grammaticalRules: grammar
    )
    return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                        phonology: phonology)
}

func occurrence(_ id: String, owner: String, word: Int, segments: Range<Int>) -> AnalyzedPhonologicalPhrase.MorphemeOccurrence {
    .init(grammaticalWordID: owner, morphemeID: id, spans: [.init(wordIndex: word, segments: segments)])
}

func finalLocations(of application: Application, in trace: PhraseRealizationTrace) -> [ConnectedSpeechAlignment.Address] {
    let outputs = Set(application.targetOutputs.map { ConnectedSpeechAlignment.Address(word: $0.wordIndex, segment: $0.segmentIndex) })
    guard let alignment = trace.connectedSpeechAlignment else {
        return application.targetOutputs.map { .init(word: $0.wordIndex, segment: $0.segmentIndex) }
    }
    return alignment.origins.enumerated().flatMap { wordIndex, origins in
        origins.enumerated().compactMap { segmentIndex, origin in
            switch origin {
            case let .wordOutput(source) where outputs.contains(source): .init(word: wordIndex, segment: segmentIndex)
            default: nil
            }
        }
    }
}

func demonstrateWelshMutation() throws {
    let possessor = try PhonologicalForm(id: "ei", syllables: [.init(nucleus: ["i"], stress: .unstressed)])
    let noun = try PhonologicalForm(id: "cath", syllables: [.init(coda: ["θ"], nucleus: ["a"], onset: ["k"], stress: .primary)])
    let variety = try makeLanguage(id: "welsh-mutation-example", forms: [possessor, noun], grammar: [
        .init(id: "soft", output: Phone("ɡ"), precedingMorphemeID: "poss.his", target: .id("k")),
        .init(id: "aspirate", output: Phone("x"), precedingMorphemeID: "poss.her", target: .id("k"))
    ])
    let phrase = try PhonologicalPhrase(id: "possessed-cat", forms: [possessor.id, noun.id], boundaries: [.word])
    func analysis(_ possessorID: String, nounEnd: Int = 3) throws -> AnalyzedPhonologicalPhrase {
        try AnalyzedPhonologicalPhrase(phrase: phrase, morphemes: [
            occurrence(possessorID, owner: "grammatical-word-0", word: 0, segments: 0..<1),
            occurrence("cat", owner: "grammatical-word-1", word: 1, segments: 0..<nounEnd)
        ])
    }

    let cases = [("poss.his", "ɡ", "soft"), ("poss.her", "x", "aspirate")]
    try cases.forEach { morphemeID, surface, ruleID in
        let trace = try variety.trace(analyzedPhrase: analysis(morphemeID))
        let onset = trace.phraseTrace.syllables[1][0].onset
        precondition(onset == [.realized(Phone(surface))])
        precondition(trace.applications == [
            .init(ruleID: ruleID, targetInput: Address(wordIndex: 1, segmentIndex: 0),
                  targetOutputs: [Address(wordIndex: 1, segmentIndex: 0)], targetOccurrence: 1,
                  triggerInput: Address(wordIndex: 0, segmentIndex: 0), triggerOccurrence: 0)
        ])
        print("\(morphemeID) selects [\(surface)] via \(ruleID)")
    }

    let plain = try variety.realize(phrase: phrase)
    let unmatched = try variety.trace(analyzedPhrase: analysis("poss.unrecognized"))
    precondition(plain[1][0].onset == [.realized(Phone("k"))])
    precondition(unmatched.phraseTrace.syllables == plain && unmatched.applications.isEmpty)
    print("Plain phrase or unmatched morpheme ID retains [k]")

    let incomplete = try analysis("poss.his", nounEnd: 2)
    do {
        _ = try variety.trace(analyzedPhrase: incomplete)
        preconditionFailure("An underlying noun segment has no owner")
    } catch let error as AnalyzedPhonologicalPhrase.ValidationError {
        precondition(error.path == ["forms", "1", "segments", "2"])
        print("Incomplete ownership at \(error.path.joined(separator: "/"))")
    }
}

func demonstrateAlignment() throws {
    let closed = try PhonologicalForm(id: "closed", syllables: [.init(coda: ["k"], nucleus: ["a"], stress: .primary)])
    let open = try PhonologicalForm(id: "open", syllables: [.init(nucleus: ["a"], stress: .primary)])
    let sequence = try SequenceRule(id: "split-coda", pattern: [.id("k")], atEnd: true, output: [
        .init(material: .phone(Phone("p"), sources: [0]), placement: .input(0), moras: .specified([])),
        .init(material: .input(0), placement: .input(0), moras: .specified([]))
    ])
    let move = try ConnectedSpeechRule(id: "move-voiced-coda", edit: .moveCoda(Phone("ɡ")), following: .only([open.id]))
    let variety = try makeLanguage(
        id: "alignment-example", forms: [closed, open],
        grammar: [.init(id: "voice-coda", output: Phone("ɡ"), precedingMorphemeID: "stem", target: .id("k"))],
        sequence: [sequence], phraseProfile: PhrasePhonology(connectedSpeechRules: [move])
    )
    let phrase = try PhonologicalPhrase(id: "moved-coda", forms: [closed.id, open.id], boundaries: [.word])
    let analysis = try AnalyzedPhonologicalPhrase(phrase: phrase, morphemes: [
        occurrence("stem", owner: "grammatical-word-0", word: 0, segments: 0..<1),
        occurrence("suffix", owner: "grammatical-word-0", word: 0, segments: 1..<2),
        occurrence("vowel", owner: "grammatical-word-1", word: 1, segments: 0..<1)
    ])
    let trace = try variety.trace(analyzedPhrase: analysis)
    guard let application = trace.applications.first else { preconditionFailure("Expected the coda phone choice") }
    let phraseTrace = trace.phraseTrace
    precondition(phraseTrace.wordTraces[0].alignment.inputOutputs[1] == [1, 2])
    precondition(application.targetOutputs == [Address(wordIndex: 0, segmentIndex: 2)])
    precondition(phraseTrace.syllables[0][0].coda == [.realized(Phone("p"))])
    precondition(phraseTrace.syllables[1][0].onset == [.realized(Phone("ɡ"))])
    let destinations = finalLocations(of: application, in: phraseTrace)
    precondition(destinations == [.init(word: 1, segment: 0)])
    print("Toy coda choice moves from word output 0:2 to final phrase slot 1:0")
}
