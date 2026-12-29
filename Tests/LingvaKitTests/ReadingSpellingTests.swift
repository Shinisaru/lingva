import LingvaKit
import XCTest

final class ReadingSpellingTests: XCTestCase {
    func testArabicMarksAndCanonicalUnicodeFollowLogicalUnitPositions() throws {
        let arabic = try singleFixture(id: "bab", text: "بَاب", units: ["ب", "َ", "ا", "ب"], direction: .rightToLeft,
                                       onset: ["b"], nucleus: ["aː"], coda: ["b"])
        let arabicTarget = try target(arabic, link: "bab")
        let arabicResult = try check(convention(arabic, texts: ["َ", "ا"], phonemes: ["aː"]), arabicTarget, units: [2, 1],
                                     alignment: aligned(arabic, link: "bab", units: [2, 1], segments: 1..<2), using: arabic)
        XCTAssertEqual(arabicResult.check.outcome, .fits)
        XCTAssertEqual(arabicResult.check.unitPositions, [1, 2])
        XCTAssertEqual(arabicResult.check.unitTexts, ["َ", "ا"])
        XCTAssertNil(arabicResult.check.link.spokenFormIDs)

        let unicode = try singleFixture(id: "acute", text: "\u{00E9}", units: ["e\u{0301}"], direction: .leftToRight,
                                        onset: [], nucleus: ["e"], coda: [])
        let unicodeResult = try check(
            convention(unicode, texts: ["\u{00E9}"], phonemes: ["e"]), target(unicode, link: "acute"), units: [0],
            alignment: aligned(unicode, link: "acute", units: [0], segments: 0..<1), using: unicode
        )
        XCTAssertEqual(unicodeResult.check.outcome, .fits)
        XCTAssertEqual(unicodeResult.check.unitTexts.first?.unicodeScalars.map(\.value), [0x65, 0x301])
    }

    func testConventionExceptionStaysOnItsReadingLinkAndCanLicenseAnAlternative() throws {
        let fixture = try readFixture()
        let regular = Convention.Alternative(unitTexts: ["ea"], target: .segments(["iː"]))
        let marked = Convention.Alternative(unitTexts: ["ea"], target: .segments(["ɛ"]))
        let silent = Convention.Alternative(unitTexts: ["ea"], target: .silent)
        let rule = Convention(id: "limited", languageID: fixture.language.id, systemID: "writing", entryIDs: ["read"],
                              alternatives: [regular], exceptions: [
            .init(id: "past-exception", entryID: "read", linkID: "past", alternatives: [silent, marked])
        ])
        let past = try check(rule, target(fixture, link: "past"), units: [1],
                             alignment: aligned(fixture, link: "past", units: [1], segments: 1..<2), using: fixture)
        let participle = try check(rule, target(fixture, link: "participle"), units: [1],
                                   alignment: aligned(fixture, link: "participle", units: [1], segments: 1..<2), using: fixture)
        XCTAssertEqual(past.check.exceptionID, "past-exception")
        XCTAssertEqual(past.check.alternatives, [silent, marked])
        XCTAssertEqual(past.check.reason, .matchesAlternative(1))
        XCTAssertEqual(participle.check.reason, .correspondenceMismatch)
        XCTAssertEqual(participle.check.alternatives, [regular])
        XCTAssertNil(participle.check.exceptionID)
        XCTAssertEqual(past.check.observed, participle.check.observed)
    }

    func testConventionUsesSelectedReadCellsEvenWhenPastAndParticipleSoundAlike() throws {
        let fixture = try readFixture()
        let base = try target(fixture, link: "base")
        let past = try target(fixture, link: "past")
        let participle = try target(fixture, link: "participle")
        let baseRule = convention(fixture, use: "base", texts: ["ea"], phonemes: ["iː"])
        let pastRule = convention(fixture, use: "past", texts: ["ea"], phonemes: ["ɛ"])
        let participleRule = convention(fixture, use: "participle", texts: ["ea"], phonemes: ["ɛ"])
        let rows: [(Target, Convention, String, String)] = [
            (base, baseRule, "base", "iː"), (past, pastRule, "past", "ɛ"), (participle, participleRule, "participle", "ɛ")
        ]
        let results = try rows.map { selected, rule, use, phoneme in
            let evidence = aligned(fixture, link: selected.linkID, units: [1], segments: 1..<2)
            let result = try check(rule, selected, units: [1], alignment: evidence, using: fixture)
            XCTAssertEqual(result.check.outcome, .fits)
            XCTAssertEqual(result.check.context.entryID, "read")
            XCTAssertEqual(result.check.context.features["verb-form"], .specified(use))
            XCTAssertEqual(result.check.observed, .segments([phoneme]))
            XCTAssertEqual(result.readingID, selected.reading.id)
            XCTAssertEqual(result.grammaticalWordID, "verb")
            XCTAssertEqual(result.spokenFormIDs, selected.reading.phrase.forms)
            return result
        }
        XCTAssertEqual(results.map(\.check.link.spokenFormIDs), [["riːd"], nil, nil])
        XCTAssertEqual(results[1].spokenFormIDs, results[2].spokenFormIDs)
        XCTAssertNotEqual(results[1].readingID, results[2].readingID)

        let excluded = try check(pastRule, participle, units: [1],
                                 alignment: aligned(fixture, link: "participle", units: [1], segments: 1..<2), using: fixture)
        XCTAssertEqual(excluded.check.reason, .conditionMismatch(["verb-form"]))
    }

    func testDetailedWordOwnsOnlyItsSegmentsEvenWhenItSharesASpokenOccurrence() throws {
        let fixture = try readFixture()
        let original = try target(fixture, link: "past").reading
        let reading = Reading(id: "split", languageID: fixture.language.id, phrase: original.phrase,
                              words: [.init(id: "left"), .init(id: "right"), .init(id: "unexpressed")], morphemes: [
            occurrence("l1", word: "left", index: 0, segments: 0..<1),
            occurrence("l2", word: "left", index: 0, segments: 1..<2),
            occurrence("r", word: "right", index: 0, segments: 2..<3)
        ])
        let links = [Link(id: "split", systemID: "writing", spellingID: "read", grammaticalReadingID: "split")]
        let selected = Target(linkID: "split", reading: reading, grammaticalWordID: "left")
        try validate(aligned(fixture, link: "split", units: [0, 1], segments: 0..<2), selected, using: fixture, links: links)
        assertInvalid(["groups", "0", "target", "spans", "0", "segments"]) {
            try validate(aligned(fixture, link: "split", units: [1], segments: 1..<3), selected, using: fixture, links: links)
        }
        let unexpressed = Target(linkID: "split", reading: reading, grammaticalWordID: "unexpressed")
        assertInvalid(["grammaticalWordID"]) {
            try validate(.init(languageID: fixture.language.id, linkID: "split", groups: []), unexpressed, using: fixture, links: links)
        }
    }

    func testForeignAndStaleTargetsFailAtTheirAuthoredFields() throws {
        let fixture = try readFixture()
        let past = try target(fixture, link: "past")
        let alignment = aligned(fixture, link: "past", units: [1], segments: 1..<2)
        assertInvalid(["links", "1", "grammaticalReadingID"]) {
            try validate(alignment, .init(linkID: "past", reading: target(fixture, link: "base").reading, grammaticalWordID: "verb"),
                         using: fixture)
        }
        let staleSpeech = Link(id: "past", systemID: "writing", spellingID: "read", spokenFormIDs: ["riːd"], grammaticalReadingID: "past")
        assertInvalid(["links", "1", "spokenFormIDs"]) {
            try validate(alignment, past, using: fixture, links: [fixture.links[0], staleSpeech])
        }
        assertInvalid(["links", "4", "id"]) {
            try validate(alignment, past, using: fixture, links: fixture.links + [fixture.links[1]])
        }
        assertInvalid(["linkID"]) {
            try validate(aligned(fixture, link: "participle", units: [1], segments: 1..<2), past, using: fixture)
        }
        assertInvalid(["languageID"]) {
            try validate(.init(languageID: "foreign", linkID: "past", groups: alignment.groups), past, using: fixture)
        }
        assertInvalid(["grammaticalWordID"]) {
            try validate(alignment, .init(linkID: "past", reading: past.reading, grammaticalWordID: "missing"), using: fixture)
        }
        let stale = try XCTUnwrap(fixture.language.phonologicalForms["riːd"])
        let revised = try Language(id: fixture.language.id, name: "Revised", phonologicalForms: [stale.id: stale],
                                   phonology: fixture.language.phonology)
        assertInvalid(["readings", "0", "forms", "0"]) {
            try WritingDescription.validateReadingAlignment(alignment, for: past, in: revised, words: fixture.words,
                                                    systems: fixture.systems, links: fixture.links)
        }
    }

    func testMixedCoverageKeepsRepeatedSpokenFormPositionsAndWordOwnershipDistinct() throws {
        let fixture = try readFixture()
        let phrase = try PhonologicalPhrase(id: "repeated", forms: ["red", "red"], boundaries: [.word])
        let first = Reading.Word.withLexicalReference(id: "first", reference: .selectingCell(entryID: "read", cellID: "past", formID: "shared"))
        let second = Reading.Word.withLexicalReference(id: "second",
                                                       reference: .selectingCell(entryID: "read", cellID: "participle", formID: "shared"))
        let reading = Reading(id: "mixed", languageID: fixture.language.id, phrase: phrase, words: [first, second], morphemes: [
            occurrence("detailed-read", word: first.id, index: 0, segments: 0..<3)
        ])
        let link = Link(id: "mixed", systemID: "writing", spellingID: "repeated", grammaticalReadingID: reading.id)
        let claim = WordStructure.WholeFormCoverage(grammaticalWordID: second.id, spokenPositions: [.init(readingID: reading.id, wordIndex: 1)])
        let selected = Target(linkID: link.id, reading: reading, grammaticalWordID: second.id, wholeForms: [claim])
        let alignment = aligned(fixture, link: link.id, units: [5], form: 1, segments: 1..<2)
        let rule = convention(fixture, use: "participle", texts: ["ea"], phonemes: ["ɛ"])
        let result = try check(rule, selected, units: [5], alignment: alignment, using: fixture, links: [link])
        XCTAssertEqual(result.spokenFormIDs, ["red", "red"])
        XCTAssertEqual(result.grammaticalWordID, second.id)
        XCTAssertEqual(result.check.outcome, .fits)
        XCTAssertNil(result.check.link.spokenFormIDs)

        assertInvalid(["groups", "0", "target", "spans", "0", "segments"]) {
            try validate(aligned(fixture, link: link.id, units: [5], form: 0, segments: 1..<2), selected, using: fixture, links: [link])
        }
        let foreign = WordStructure.WholeFormCoverage(grammaticalWordID: second.id, spokenPositions: [.init(readingID: "stale", wordIndex: 1)])
        assertInvalid(["readings", "0", "wholeForms", "0", "spokenPositions", "0", "readingID"]) {
            try validate(alignment, .init(linkID: link.id, reading: reading, grammaticalWordID: second.id, wholeForms: [foreign]),
                         using: fixture, links: [link])
        }
    }

    func testSilenceIsExplicitAndASecondRepeatedLetterRemainsAddressable() throws {
        let fixture = try singleFixture(id: "knee", text: "knee", units: ["k", "n", "e", "e"], direction: .leftToRight,
                                        onset: ["n"], nucleus: ["iː"], coda: [])
        let target = try target(fixture, link: "knee")
        let rule = Convention(id: "silence", languageID: fixture.language.id, systemID: "writing",
                              alternatives: [.init(unitTexts: ["k"], target: .silent)])
        let partial = aligned(fixture, link: "knee", units: [3], segments: 1..<2)
        let silence = Alignment(languageID: fixture.language.id, linkID: "knee",
                                groups: partial.groups + [.init(unitPositions: [0], target: .silent)])
        let unspecified = try check(rule, target, units: [0], alignment: partial, using: fixture)
        let specified = try check(rule, target, units: [0], alignment: silence, using: fixture)
        XCTAssertEqual(unspecified.check.reason, .missingAlignment([0]))
        XCTAssertNil(unspecified.check.observed)
        XCTAssertEqual(specified.check.outcome, .fits)
        XCTAssertEqual(specified.check.observed, .silent)

        let vowelRule = convention(fixture, texts: ["e"], phonemes: ["iː"])
        let trailing = try check(vowelRule, target, units: [3], alignment: silence, using: fixture)
        let preceding = try check(vowelRule, target, units: [2], alignment: silence, using: fixture)
        XCTAssertEqual(trailing.check.outcome, .fits)
        XCTAssertEqual(preceding.check.reason, .missingAlignment([2]))
    }

    func testUnknownGrammaticalUseStaysUnresolvedWithTheSameTextAndSpeech() throws {
        let fixture = try readFixture()
        let rule = convention(fixture, use: "past", texts: ["ea"], phonemes: ["ɛ"])
        let evidence = aligned(fixture, link: "unknown", units: [1], segments: 1..<2)
        let result = try check(rule, target(fixture, link: "unknown"), units: [1], alignment: evidence, using: fixture)
        XCTAssertEqual(result.spokenFormIDs, ["red"])
        XCTAssertEqual(result.check.context.entryID, "read")
        XCTAssertEqual(result.check.context.features["verb-form"], .unknown)
        XCTAssertEqual(result.check.outcome, .insufficientInformation)
        XCTAssertEqual(result.check.reason, .unresolvedConditions(["verb-form"]))
    }
}

private extension ReadingSpellingTests {
    struct Fixture {
        let language: Language
        let links: [Link]
        let readings: [Reading]
        let systems: [WritingSystem]
        let words: WordStructure
    }

    typealias Alignment = WritingDescription.SpellingAlignment
    typealias Check = WritingDescription.ReadingSpellingConventionCheck
    typealias Convention = WritingDescription.SpellingConvention
    typealias Link = WritingDescription.Link
    typealias Reading = PreparedGrammaticalReading
    typealias Target = WritingDescription.ReadingSpellingTarget

    func aligned(_ fixture: Fixture, link: String, units: [Int], form: Int = 0, segments: Range<Int>) -> Alignment {
        .init(languageID: fixture.language.id, linkID: link, groups: [
            .init(unitPositions: units, target: .segments([.init(linkID: link, formIndex: form, segments: segments)]))
        ])
    }

    func assertInvalid(
        _ path: [String], file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Void
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual((error as? WritingDescription.ValidationError)?.path, path, file: file, line: line)
        }
    }

    func check(
        _ convention: Convention, _ target: Target, units: [Int], alignment: Alignment, using fixture: Fixture, links: [Link]? = nil
    ) throws -> Check {
        try WritingDescription.checkReadingSpellingConvention(convention, for: target, unitPositions: units, alignment: alignment,
                                                       in: fixture.language, words: fixture.words, systems: fixture.systems,
                                                       links: links ?? fixture.links)
    }

    func convention(_ fixture: Fixture, use: String? = nil, texts: [String], phonemes: [Phoneme.ID]) -> Convention {
        .init(id: "check", languageID: fixture.language.id, systemID: "writing", conditions: use.map { ["verb-form": $0] } ?? [:],
              alternatives: [.init(unitTexts: texts, target: .segments(phonemes))])
    }

    func occurrence(_ id: String, word: String, index: Int, segments: Range<Int>) -> Reading.MorphemeOccurrence {
        .init(id: id, morphemeID: "stem", grammaticalWordID: word, spans: [.init(wordIndex: index, segments: segments)])
    }

    func readFixture() throws -> Fixture {
        // The labels identify the fixture phonemes. The shared helper supplies placeholder features.
        let phonemes = ["r", "d"].map(PhonemeFixture.consonant(id:)) + ["iː", "ɛ"].map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        let base = try PhonologicalForm(id: "riːd", syllables: [.init(coda: ["d"], nucleus: ["iː"], onset: ["r"], stress: .primary)])
        let past = try PhonologicalForm(id: "red", syllables: [.init(coda: ["d"], nucleus: ["ɛ"], onset: ["r"], stress: .primary)])
        let language = try Language(id: "english", name: "English read", phonologicalForms: [base.id: base, past.id: past],
                                    phonology: phonology)
        let uses = ["base", "past", "participle"]
        let entry = WordEntry.withParadigm(id: "read", senses: [], forms: [
            .init(id: "base", phonologicalFormIDs: [base.id]), .init(id: "shared", phonologicalFormIDs: [past.id])
        ], cells: uses.map { use in
            .init(id: use, values: ["verb-form": use], formIDs: [use == "base" ? "base" : "shared"])
        })
        let grammar = try Grammar(languageID: language.id, categories: ["verb-form": Set(uses)], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [entry])
        let readings = try (uses + ["unknown"]).map { use in
            let phrase = try PhonologicalPhrase(id: "speech-\(use)", forms: [use == "base" ? base.id : past.id], boundaries: [])
            let reference: Reading.Word.LexicalReference = use == "unknown"
                ? .init(entryID: entry.id, formID: "shared")
                : .selectingCell(entryID: entry.id, cellID: use, formID: use == "base" ? "base" : "shared")
            return Reading(id: use, languageID: language.id, phrase: phrase, words: [
                .withLexicalReference(id: "verb", reference: reference, features: use == "unknown" ? ["verb-form": .init(value: .unknown)] : [:])
            ], morphemes: [occurrence("stem-use", word: "verb", index: 0, segments: 0..<3)])
        }
        let system = WritingSystem(id: "writing", units: ["r", "ea", "d", " "].map { .init(id: $0, text: $0) }, spellings: [
            .init(id: "read", text: "read", unitIDs: ["r", "ea", "d"]),
            .init(id: "repeated", text: "read read", unitIDs: ["r", "ea", "d", " ", "r", "ea", "d"])
        ])
        let links = readings.map { reading in
            Link(id: reading.id, systemID: system.id, spellingID: "read", spokenFormIDs: reading.id == "base" ? reading.phrase.forms : nil,
                 grammaticalReadingID: reading.id)
        }
        return .init(language: language, links: links, readings: readings, systems: [system], words: words)
    }

    func singleFixture(
        id: String, text: String, units: [String], direction: WritingSystem.Direction, onset: [Phoneme.ID], nucleus: [Phoneme.ID],
        coda: [Phoneme.ID]
    ) throws -> Fixture {
        let inventory = Set(onset + coda).map(PhonemeFixture.consonant(id:)) + Set(nucleus).map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
        let syllable = try Syllable(coda: coda, nucleus: nucleus, onset: onset, stress: .primary)
        let form = try PhonologicalForm(id: id, syllables: [syllable])
        let language = try Language(id: id, name: id, phonologicalForms: [id: form], phonology: phonology)
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [])
        let phrase = try PhonologicalPhrase(id: "speech", forms: [id], boundaries: [])
        let reading = Reading(id: id, languageID: language.id, phrase: phrase, words: [.init(id: "verb")], morphemes: [
            occurrence("whole", word: "verb", index: 0, segments: 0..<(onset.count + nucleus.count + coda.count))
        ])
        let system = WritingSystem(id: "writing", direction: direction, units: Set(units).sorted().map { .init(id: $0, text: $0) },
                                   spellings: [.init(id: id, text: text, unitIDs: units)])
        let link = Link(id: id, systemID: system.id, spellingID: id, grammaticalReadingID: reading.id)
        return .init(language: language, links: [link], readings: [reading], systems: [system], words: words)
    }

    func target(_ fixture: Fixture, link: String) throws -> Target {
        .init(linkID: link, reading: try XCTUnwrap(fixture.readings.first { $0.id == link }), grammaticalWordID: "verb")
    }

    func validate(_ alignment: Alignment, _ target: Target, using fixture: Fixture, links: [Link]? = nil) throws {
        try WritingDescription.validateReadingAlignment(alignment, for: target, in: fixture.language, words: fixture.words,
                                                 systems: fixture.systems, links: links ?? fixture.links)
    }
}
