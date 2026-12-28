import LingvaKit

@main
struct GrammaticalReadingExample {
    static func main() throws {
        let language = try makeLanguage()
        let grammar = try Grammar(languageID: language.id, categories: [
            "gender": ["feminine", "masculine"], "number": ["singular"], "person": ["third"]
        ], morphemes: [
            .withLicensedBundles(id: "poss.his", licensedBundles: [possessorFeatures(gender: "masculine")]),
            .withLicensedBundles(id: "poss.her", licensedBundles: [possessorFeatures(gender: "feminine")]),
            .init(id: "cat")
        ])

        let examples = [
            (id: "his-cat", morpheme: "poss.his", gender: "masculine", label: "ei gath (‘his cat’)", phone: "ɡ", rule: "soft"),
            (id: "her-cat", morpheme: "poss.her", gender: "feminine", label: "ei chath (‘her cat’)", phone: "x", rule: "aspirate")
        ]
        try examples.forEach { example in
            let reading = try makeReading(id: example.id, languageID: language.id, morphemeID: example.morpheme, gender: example.gender)
            let projection = try grammar.project(reading, in: language)
            let trace = try language.trace(analyzedPhrase: projection.analysis)
            let onset = trace.phraseTrace.syllables[1][0].onset
            precondition(onset == [.realized(Phone(example.phone))])
            precondition(trace.applications.count == 1)
            let application = trace.applications[0]
            precondition(application.ruleID == example.rule)

            // Trace addresses index the projection. The projection preserves each original occurrence ID.
            let triggerID = projection.morphemeOccurrenceIDs[application.triggerOccurrence]
            let targetID = projection.morphemeOccurrenceIDs[application.targetOccurrence]
            precondition(triggerID == "\(reading.id)-possessor" && targetID == "\(reading.id)-noun")
            print("\(example.label) has noun onset [\(example.phone)] via \(application.ruleID), from \(triggerID) to \(targetID).")
        }

        let withBreak = try makeReading(id: "his-cat-break", languageID: language.id, morphemeID: "poss.his", gender: "masculine",
                                        boundary: .prosodicBreak)
        let blocked = try grammar.project(withBreak, in: language)
        let blockedTrace = try language.trace(analyzedPhrase: blocked.analysis)
        precondition(blockedTrace.phraseTrace.syllables[1][0].onset == [.realized(Phone("k"))])
        precondition(blockedTrace.applications.isEmpty)
        print("With a prosodic break, the noun onset is [k].")

        let contradictory = try makeReading(id: "contradictory-cat", languageID: language.id, morphemeID: "poss.his", gender: "feminine")
        do {
            try grammar.validate(contradictory)
            preconditionFailure("Expected the incompatible possessor bundle to fail")
        } catch let error as Grammar.ValidationError {
            precondition(error.path == ["words", "0", "features", "gender", "value"])
            print("Contradictory possessor rejected at \(error.path.joined(separator: "/")).")
        }
    }
}

private extension GrammaticalReadingExample {
    static func consonant(_ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation) -> Phoneme {
        let features = Consonant(manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        return Phoneme(id: id, kind: .consonant(features), phonation: .voiceless, nasality: .oral, quantity: .short)
    }

    static func makeLanguage() throws -> Language {
        // The small inventory and syllables illustrate the initial mutation contrast.
        let ei = try PhonologicalForm(id: "ei", syllables: [.init(nucleus: ["i"], stress: .unstressed)])
        let cath = try PhonologicalForm(id: "cath", syllables: [.init(coda: ["θ"], nucleus: ["a"], onset: ["k"], stress: .primary)])
        let inventory = [
            vowel("a", height: .open), vowel("i", height: .close),
            consonant("k", manner: .stop, place: .velar), consonant("θ", manner: .fricative, place: .dental)
        ]
        let phonemes = Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) })
        let phones = phonemes.mapValues { Set([AllophonicRule(conditions: [], output: Phone($0.id))]) }
        let phonology = try Phonology(phonemeRules: phones, phonemes: phonemes, grammaticalRules: [
            .init(id: "soft", output: Phone("ɡ"), precedingMorphemeID: "poss.his", target: .id("k")),
            .init(id: "aspirate", output: Phone("x"), precedingMorphemeID: "poss.her", target: .id("k"))
        ])
        return try Language(id: "welsh-grammar-example", name: "Welsh mutation example",
                            phonologicalForms: [ei.id: ei, cath.id: cath], phonology: phonology)
    }

    static func makeReading(
        id: String, languageID: String, morphemeID: String, gender: String, boundary: PhonologicalPhrase.Boundary = .word
    ) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: id, forms: ["ei", "cath"], boundaries: [boundary])
        let possessorWord = "\(id)-possessor-word"
        let nounWord = "\(id)-noun-word"
        let possessorOccurrence = "\(id)-possessor"
        let features = possessorFeatures(gender: gender).mapValues { value in
            PreparedGrammaticalReading.Feature(value: .specified(value), realization: .morpheme(possessorOccurrence))
        }
        return PreparedGrammaticalReading(id: id, languageID: languageID, phrase: phrase, words: [
            .withFeatures(id: possessorWord, features: features),
            .init(id: nounWord)
        ], morphemes: [
            // Each span counts segments from zero within a phonological word.
            .init(id: possessorOccurrence, morphemeID: morphemeID, grammaticalWordID: possessorWord,
                  spans: [.init(wordIndex: 0, segments: 0..<1)]),
            .init(id: "\(id)-noun", morphemeID: "cat", grammaticalWordID: nounWord,
                  spans: [.init(wordIndex: 1, segments: 0..<3)])
        ])
    }

    static func possessorFeatures(gender: String) -> [String: String] {
        ["gender": gender, "number": "singular", "person": "third"]
    }

    static func vowel(_ id: String, height: Vowel.Height) -> Phoneme {
        let quality = Vowel.Quality(height: height, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        return Phoneme(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: .short)
    }
}
