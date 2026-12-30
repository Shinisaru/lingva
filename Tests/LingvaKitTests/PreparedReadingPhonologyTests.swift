import LingvaKit
import XCTest

final class PreparedReadingPhonologyTests: XCTestCase {
    func testChintangProjectionOrdersDiscontinuousSpansAndPreservesHosting() throws {
        // Bickel et al. (2007), examples (50b) and (50′b). Segment IDs index the cited regions.
        let phrase = try PhonologicalPhrase(id: "50b", forms: ["ya", "kha", "u", "cepte"], boundaries: [.word, .word, .word])
        let reading = Reading(id: "50b", languageID: "ctn", phrase: phrase, words: [.init(id: "verb")], morphemes: [
            .init(id: "suffix-local", morphemeID: "e", grammaticalWordID: "verb", spans: [.init(wordIndex: 3, segments: 4..<5)]),
            .init(id: "prefix-u", morphemeID: "u", grammaticalWordID: "verb", spans: [.init(wordIndex: 2, segments: 0..<1)],
                  prosodicHost: .init(readingID: "50b", wordIndex: 3)),
            .init(id: "stem-local", morphemeID: "stem", grammaticalWordID: "verb",
                  spans: [.init(wordIndex: 3, segments: 0..<4), .init(wordIndex: 0, segments: 0..<2)]),
            .init(id: "prefix-kha", morphemeID: "kha", grammaticalWordID: "verb", spans: [.init(wordIndex: 1, segments: 0..<2)],
                  prosodicHost: .init(readingID: "50b", wordIndex: 2))
        ])
        let grammar = try Grammar(languageID: "ctn", categories: [:], morphemes: ["e", "u", "stem", "kha"].map { .init(id: $0) })
        let projection = try grammar.project(reading, in: chintangLanguage())

        XCTAssertEqual(projection.reading, reading)
        XCTAssertEqual(projection.analysis.phrase, phrase)
        XCTAssertEqual(projection.morphemeOccurrenceIDs, ["stem-local", "prefix-kha", "prefix-u", "suffix-local"])
        XCTAssertEqual(projection.analysis.morphemes.map(\.grammaticalWordID), ["verb", "verb", "verb", "verb"])
        XCTAssertEqual(projection.analysis.morphemes.map(\.prosodicHost), [nil, 2, 3, nil])
        XCTAssertEqual(projection.analysis.morphemes.map(\.spans), [
            [.init(wordIndex: 0, segments: 0..<2), .init(wordIndex: 3, segments: 0..<4)],
            [.init(wordIndex: 1, segments: 0..<2)],
            [.init(wordIndex: 2, segments: 0..<1)],
            [.init(wordIndex: 3, segments: 4..<5)]
        ])
    }

    func testDisplacedGrammaticalPhoneKeepsItsPreparedOccurrenceCorrespondence() throws {
        let closed = try PhonologicalForm(id: "closed", syllables: [.init(coda: ["k"], nucleus: ["a"], stress: .primary)])
        let open = try PhonologicalForm(id: "open", syllables: [.init(nucleus: ["a"], stress: .primary)])
        let sequence = try SequenceRule(id: "split-coda", pattern: [.id("k")], atEnd: true, output: [
            .init(material: .phone(Phone("p"), sources: [0]), placement: .input(0), moras: .specified([])),
            .init(material: .input(0), placement: .input(0), moras: .specified([]))
        ])
        let move = try ConnectedSpeechRule(id: "move-voiced-coda", edit: .moveCoda(Phone("ɡ")), following: .only([open.id]))
        let language = try makeLanguage(
            id: "displacement", forms: [closed, open], vowels: ["a"], consonants: ["k"],
            rules: [.init(id: "voice-coda", output: Phone("ɡ"), precedingMorphemeID: "stem", target: .id("k"))],
            sequence: [sequence], phraseProfile: PhrasePhonology(connectedSpeechRules: [move])
        )
        let grammar = try Grammar(languageID: "displacement", categories: [:], morphemes: ["stem", "suffix", "vowel"].map { .init(id: $0) })
        let phrase = try PhonologicalPhrase(id: "moved-coda", forms: [closed.id, open.id], boundaries: [.word])
        let reading = Reading(id: "moved-coda", languageID: "displacement", phrase: phrase,
                              words: [.init(id: "first"), .init(id: "second")], morphemes: [
            .init(id: "vowel-local", morphemeID: "vowel", grammaticalWordID: "second", spans: [.init(wordIndex: 1, segments: 0..<1)]),
            .init(id: "suffix-local", morphemeID: "suffix", grammaticalWordID: "first", spans: [.init(wordIndex: 0, segments: 1..<2)]),
            .init(id: "stem-local", morphemeID: "stem", grammaticalWordID: "first", spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
        let projection = try grammar.project(reading, in: language)
        let trace = try language.trace(analyzedPhrase: projection.analysis)
        XCTAssertEqual(try language.realize(analyzedPhrase: projection.analysis), trace.phraseTrace.syllables)
        XCTAssertEqual(projection.morphemeOccurrenceIDs, ["stem-local", "suffix-local", "vowel-local"])
        XCTAssertEqual(projection.analysis.morphemes.map(\.grammaticalWordID), ["first", "first", "second"])
        XCTAssertEqual(projection.overlayIndex(for: "stem-local"), 0)
        XCTAssertEqual(projection.overlayIndex(for: "suffix-local"), 1)
        XCTAssertEqual(trace.applications, [
            .init(ruleID: "voice-coda", targetInput: .init(wordIndex: 0, segmentIndex: 1),
                  targetOutputs: [.init(wordIndex: 0, segmentIndex: 2)], targetOccurrence: 1,
                  triggerInput: .init(wordIndex: 0, segmentIndex: 0), triggerOccurrence: 0)
        ])
        XCTAssertEqual(trace.phraseTrace.wordTraces[0].alignment.inputOutputs[1], [1, 2])
        XCTAssertEqual(trace.phraseTrace.syllables[0][0].coda, [.realized(Phone("p"))])
        XCTAssertEqual(trace.phraseTrace.syllables[1][0].onset, [.realized(Phone("ɡ"))])
        let alignment = try XCTUnwrap(trace.phraseTrace.connectedSpeechAlignment)
        XCTAssertEqual(alignment.applications, [.init(boundary: 1, ruleID: "move-voiced-coda")])
        XCTAssertEqual(alignment.origins, [
            [.wordOutput(.init(word: 0, segment: 0)), .wordOutput(.init(word: 0, segment: 1))],
            [.wordOutput(.init(word: 0, segment: 2)), .wordOutput(.init(word: 1, segment: 0))]
        ])
    }

    func testWelshLexicalPhoneOverrideSuppressesGrammaticalApplication() throws {
        let grammar = try welshGrammar()
        let language = try welshLanguage(lexicalOverride: Phone("kʰ"))
        let reading = try welshReading([("poss.his", "masculine")])
        let projection = try grammar.project(reading, in: language)
        let trace = try language.trace(analyzedPhrase: projection.analysis)

        XCTAssertEqual(projection.reading, reading)
        XCTAssertEqual(trace.phraseTrace.syllables[1][0].onset, [.realized(Phone("kʰ"))])
        XCTAssertEqual(trace.applications, [])
        XCTAssertEqual(try language.realize(analyzedPhrase: projection.analysis), trace.phraseTrace.syllables)
    }

    func testWelshPreparedReadingsFeedExistingMutationAndBreakControl() throws {
        let grammar = try welshGrammar()
        let language = try welshLanguage()
        try [
            ("poss.his", "masculine", "ɡ", "soft"),
            ("poss.her", "feminine", "x", "aspirate")
        ].forEach { morphemeID, gender, phone, ruleID in
            let reading = try welshReading([(morphemeID, gender)])
            let projection = try grammar.project(reading, in: language)
            let trace = try language.trace(analyzedPhrase: projection.analysis)
            XCTAssertEqual(projection.analysis.phrase.forms, ["ei", "cath"])
            XCTAssertEqual(projection.reading, reading)
            XCTAssertEqual(trace.phraseTrace.syllables[1][0].onset, [.realized(Phone(phone))])
            XCTAssertEqual(trace.applications.map(\.ruleID), [ruleID])
            XCTAssertEqual(try language.realize(analyzedPhrase: projection.analysis), trace.phraseTrace.syllables)
        }

        let withBreak = try welshReading([("poss.his", "masculine")], boundaries: [.prosodicBreak])
        let blocked = try grammar.project(withBreak, in: language)
        let blockedTrace = try language.trace(analyzedPhrase: blocked.analysis)
        XCTAssertEqual(blocked.reading, withBreak)
        XCTAssertEqual(blockedTrace.phraseTrace.syllables[1][0].onset, [.realized(Phone("k"))])
        XCTAssertEqual(blockedTrace.applications, [])
    }

    func testWelshProjectionRejectsContradictoryPossessorValues() throws {
        let grammar = try welshGrammar()
        let language = try welshLanguage()
        let reading = try welshReading([("poss.his", "feminine")])

        XCTAssertThrowsError(try grammar.project(reading, in: language)) { error in
            let validation = error as? Grammar.ValidationError
            XCTAssertEqual(validation?.path, ["words", "0", "features", "gender", "value"])
            XCTAssertEqual(validation?.reason.contains("incompatible"), true)
        }
    }

    func testWelshRepeatedFormsAddressTheirOwnOccurrencesAfterProjection() throws {
        let grammar = try welshGrammar()
        let language = try welshLanguage()
        let reading = try welshReading([("poss.his", "masculine"), ("poss.her", "feminine")])
        let projection = try grammar.project(reading, in: language)
        let trace = try language.trace(analyzedPhrase: projection.analysis)

        XCTAssertEqual(reading.morphemes.map(\.id), ["noun-1", "possessor-1", "noun-0", "possessor-0"])
        XCTAssertEqual(projection.reading, reading)
        XCTAssertEqual(projection.analysis.phrase.forms, ["ei", "cath", "ei", "cath"])
        XCTAssertEqual(projection.analysis.morphemes.map(\.morphemeID), ["poss.his", "cat", "poss.her", "cat"])
        XCTAssertEqual(projection.morphemeOccurrenceIDs, ["possessor-0", "noun-0", "possessor-1", "noun-1"])
        XCTAssertEqual(projection.morphemeOccurrenceIDs.map { projection.overlayIndex(for: $0) }, [0, 1, 2, 3])
        XCTAssertEqual(trace.phraseTrace.syllables[1][0].onset, [.realized(Phone("ɡ"))])
        XCTAssertEqual(trace.phraseTrace.syllables[3][0].onset, [.realized(Phone("x"))])
        XCTAssertEqual(trace.applications, [
            .init(ruleID: "soft", targetInput: .init(wordIndex: 1, segmentIndex: 0),
                  targetOutputs: [.init(wordIndex: 1, segmentIndex: 0)], targetOccurrence: 1,
                  triggerInput: .init(wordIndex: 0, segmentIndex: 0), triggerOccurrence: 0),
            .init(ruleID: "aspirate", targetInput: .init(wordIndex: 3, segmentIndex: 0),
                  targetOutputs: [.init(wordIndex: 3, segmentIndex: 0)], targetOccurrence: 3,
                  triggerInput: .init(wordIndex: 2, segmentIndex: 0), triggerOccurrence: 2)
        ])
        let idsByIndex = Dictionary(uniqueKeysWithValues: projection.morphemeOccurrenceIDs.enumerated().map { ($0.offset, $0.element) })
        XCTAssertEqual(trace.applications.map { idsByIndex[$0.triggerOccurrence] }, ["possessor-0", "possessor-1"])
        XCTAssertEqual(trace.applications.map { idsByIndex[$0.targetOccurrence] }, ["noun-0", "noun-1"])
    }

    func testZeroExpressionStaysInTheReadingAndLeavesLaterOvertIndicesIntact() throws {
        let grammar = try Grammar(languageID: "toy", categories: ["number": ["singular"]], morphemes: [.init(id: "stem")])
        let form = try PhonologicalForm(id: "ta", syllables: [.init(nucleus: ["a"], onset: ["t"], stress: .unannotated)])
        let language = try makeLanguage(id: "toy", forms: [form], vowels: ["a"], consonants: ["t"])
        let phrase = try PhonologicalPhrase(id: "same-forms", forms: ["ta", "ta"], boundaries: [.word])
        let morphemes: [Reading.MorphemeOccurrence] = [
            .init(id: "first-stem", morphemeID: "stem", grammaticalWordID: "first", spans: [.init(wordIndex: 0, segments: 0..<2)]),
            .init(id: "second-stem", morphemeID: "stem", grammaticalWordID: "second", spans: [.init(wordIndex: 1, segments: 0..<2)])
        ]
        let explicitZero = Reading(id: "zero", languageID: "toy", phrase: phrase, words: [
            .withFeatures(id: "first", features: ["number": .init(value: .specified("singular"), realization: .zero)]),
            .init(id: "second")
        ], morphemes: morphemes)
        let unspecified = Reading(id: "unspecified", languageID: "toy", phrase: phrase, words: [
            .withFeatures(id: "first", features: ["number": .init(value: .unknown)]),
            .init(id: "second")
        ], morphemes: morphemes)

        let zero = try grammar.project(explicitZero, in: language)
        let unknown = try grammar.project(unspecified, in: language)
        XCTAssertEqual(zero.reading, explicitZero)
        XCTAssertEqual(unknown.reading, unspecified)
        XCTAssertEqual(zero.reading.words[0].features["number"]?.realization, .zero)
        XCTAssertEqual(unknown.reading.words[0].features["number"]?.realization, .unasserted)
        XCTAssertEqual(zero.analysis, unknown.analysis)
        XCTAssertEqual(zero.analysis.morphemes.map(\.spans), [
            [.init(wordIndex: 0, segments: 0..<2)], [.init(wordIndex: 1, segments: 0..<2)]
        ])
        [zero, unknown].forEach { projection in
            XCTAssertEqual(projection.morphemeOccurrenceIDs, ["first-stem", "second-stem"])
            XCTAssertEqual(projection.overlayIndex(for: "first-stem"), 0)
            XCTAssertEqual(projection.overlayIndex(for: "second-stem"), 1)
        }
    }
}

private extension PreparedReadingPhonologyTests {
    typealias Reading = PreparedGrammaticalReading

    func chintangLanguage() throws -> Language {
        let forms = try [
            PhonologicalForm(id: "kha", syllables: [.init(nucleus: ["a"], onset: ["kh"], stress: .unannotated)]),
            PhonologicalForm(id: "u", syllables: [.init(nucleus: ["u"], stress: .unannotated)]),
            PhonologicalForm(id: "ya", syllables: [.init(nucleus: ["a"], onset: ["y"], stress: .unannotated)]),
            PhonologicalForm(id: "cepte", syllables: [
                .init(coda: ["p"], nucleus: ["e"], onset: ["c"], stress: .unannotated),
                .init(nucleus: ["e"], onset: ["t"], stress: .unannotated)
            ])
        ]
        let phonemes = ["a", "e", "u"].map(PhonemeFixture.vowel(id:)) + ["c", "kh", "p", "t", "y"].map(PhonemeFixture.consonant(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        return try Language(id: "ctn", name: "Chintang", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }

    func makeLanguage(
        id: String, forms: [PhonologicalForm], vowels: [String], consonants: [String], rules: [GrammaticalPhoneRule] = [],
        sequence: [SequenceRule] = [], phraseProfile: PhrasePhonology? = nil
    ) throws -> Language {
        let phonemes = vowels.map(PhonemeFixture.vowel(id:)) + consonants.map(PhonemeFixture.consonant(id:))
        let inventory = Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) })
        let phones = inventory.mapValues { Set([AllophonicRule(conditions: [], output: Phone($0.id))]) }
        let phonology = try Phonology(phonemeRules: phones, phonemes: inventory, sequenceRules: sequence, phrasePhonology: phraseProfile,
                                     grammaticalRules: rules)
        return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }

    func welshGrammar() throws -> Grammar {
        try Grammar(languageID: "cy", categories: [
            "gender": ["feminine", "masculine"], "number": ["singular"], "person": ["third"]
        ], morphemes: [
            .init(id: "cat"),
            .withLicensedBundles(id: "poss.his", licensedBundles: [["gender": "masculine", "number": "singular", "person": "third"]]),
            .withLicensedBundles(id: "poss.her", licensedBundles: [["gender": "feminine", "number": "singular", "person": "third"]])
        ])
    }

    func welshLanguage(lexicalOverride: Phone? = nil) throws -> Language {
        let ei = try PhonologicalForm(id: "ei", syllables: [.init(nucleus: ["i"], stress: .unstressed)])
        let cath = try PhonologicalForm(id: "cath", syllables: [.init(coda: ["θ"], nucleus: ["a"], onset: ["k"], stress: .primary)],
                                       phoneExceptions: lexicalOverride.map { [0: .init(phonemeID: "k", phone: $0)] } ?? [:])
        return try makeLanguage(id: "cy", forms: [ei, cath], vowels: ["i", "a"], consonants: ["k", "θ"], rules: [
            .init(id: "soft", output: Phone("ɡ"), precedingMorphemeID: "poss.his", target: .id("k")),
            .init(id: "aspirate", output: Phone("x"), precedingMorphemeID: "poss.her", target: .id("k"))
        ])
    }

    func welshReading(_ possessors: [(morphemeID: String, gender: String)], boundaries: [PhonologicalPhrase.Boundary]? = nil) throws -> Reading {
        let forms = possessors.flatMap { _ in ["ei", "cath"] }
        let phrase = try PhonologicalPhrase(id: "possession", forms: forms,
                                            boundaries: boundaries ?? Array(repeating: .word, count: forms.count - 1))
        let words = possessors.enumerated().flatMap { index, possessor in
            let id = "possessor-\(index)"
            let link = Reading.Feature.Realization.morpheme(id)
            return [
                Reading.Word.withFeatures(id: id, features: [
                    "gender": .init(value: .specified(possessor.gender), realization: link),
                    "number": .init(value: .specified("singular"), realization: link),
                    "person": .init(value: .specified("third"), realization: link)
                ]),
                .init(id: "noun-\(index)")
            ]
        }
        let morphemes = possessors.enumerated().flatMap { index, possessor in
            let possessiveOccurrence = "possessor-\(index)"
            let noun = "noun-\(index)"
            return [
                Reading.MorphemeOccurrence(id: possessiveOccurrence, morphemeID: possessor.morphemeID, grammaticalWordID: possessiveOccurrence,
                                           spans: [.init(wordIndex: 2 * index, segments: 0..<1)]),
                .init(id: noun, morphemeID: "cat", grammaticalWordID: noun, spans: [.init(wordIndex: 2 * index + 1, segments: 0..<3)])
            ]
        }
        return Reading(id: "possession", languageID: "cy", phrase: phrase, words: words, morphemes: Array(morphemes.reversed()))
    }
}
