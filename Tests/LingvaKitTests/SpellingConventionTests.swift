import LingvaKit
import XCTest

final class SpellingConventionTests: XCTestCase {
    func testAuthorizedVariantIsAnExplicitAlternative() throws {
        let (language, writing) = try fixture(includeInventedVariants: true)
        let main = Alternative(unitTexts: ["s"], target: .segments(["s"]))
        let variant = Alternative(unitTexts: ["z"], target: .segments(["s"]))
        let regular = convention(alternatives: [main])
        let expanded = convention(alternatives: [main, variant])
        let evidence = aligned("catz", units: [3], segments: 3..<4)
        let context = plural("CAT")
        let unlicensed = try writing.checkSpellingConvention(regular, on: "catz", unitPositions: [3], context: context,
                                                              alignment: evidence, in: language)
        XCTAssertEqual(unlicensed.outcome, .conflicts)
        let licensed = try writing.checkSpellingConvention(expanded, on: "catz", unitPositions: [3], context: context,
                                                            alignment: evidence, in: language)
        XCTAssertEqual(licensed.outcome, .fits)
        XCTAssertEqual(licensed.reason, .matchesAlternative(1))
        XCTAssertEqual(licensed.alternatives, [main, variant])
        XCTAssertNil(licensed.exceptionID)
    }

    func testConditionsRequireExplicitGrammaticalEvidence() throws {
        let (language, writing) = try fixture()
        let rule = convention(entryIDs: ["CAT"], conditions: ["number": "pl", "use": "nominal"])
        let evidence = aligned("cats", units: [3], segments: 3..<4)
        let cases: [(Context, Check.Outcome, Check.Reason)] = [
            (.init(entryID: "CAT"), .insufficientInformation, .unresolvedConditions(["number", "use"])),
            (.init(entryID: "CAT", features: ["number": .unknown, "use": .specified("nominal")]),
             .insufficientInformation, .unresolvedConditions(["number"])),
            (.init(entryID: "CAT", features: ["number": .inapplicable]), .notApplicable, .conditionMismatch(["number"])),
            (.init(entryID: "CAT", features: ["number": .specified("sg")]), .notApplicable, .conditionMismatch(["number"])),
            (.init(entryID: "BUS"), .notApplicable, .entryExcluded),
            (.init(features: ["number": .specified("pl"), "use": .specified("nominal")]), .insufficientInformation, .unresolvedEntry)
        ]
        try cases.forEach { context, outcome, reason in
            let result = try writing.checkSpellingConvention(rule, on: "cats", unitPositions: [3], context: context,
                                                            alignment: evidence, in: language)
            XCTAssertEqual(result.context, context)
            XCTAssertEqual(result.outcome, outcome)
            XCTAssertEqual(result.reason, reason)
            XCTAssertNil(result.observed)
        }
    }

    func testExceptionReplacesAlternativesForTheSelectedEntryAndLink() throws {
        let (language, writing) = try fixture(includeInventedVariants: true)
        let exceptional = Alternative(unitTexts: ["x"], target: .segments(["s"]))
        let rule = convention(exceptions: [
            .init(id: "local-x", entryID: "CAT", linkID: "catx", alternatives: [exceptional]),
            .init(id: "require-x", entryID: "CAT", linkID: "cats", alternatives: [exceptional])
        ])
        let cases: [(String, String?, Check.Outcome, Check.Reason, String?)] = [
            ("catx", "CAT", .fits, .matchesAlternative(0), "local-x"),
            ("catx", "OTHER", .conflicts, .correspondenceMismatch, nil),
            ("catx", nil, .insufficientInformation, .unresolvedEntry, nil),
            ("other-x", "CAT", .conflicts, .correspondenceMismatch, nil),
            ("cats", "CAT", .conflicts, .correspondenceMismatch, "require-x"),
            ("cats", "OTHER", .fits, .matchesAlternative(0), nil)
        ]
        try cases.forEach { link, entry, outcome, reason, exception in
            let result = try writing.checkSpellingConvention(rule, on: link, unitPositions: [3], context: plural(entry),
                                                            alignment: aligned(link, units: [3], segments: 3..<4), in: language)
            XCTAssertEqual(result.outcome, outcome)
            XCTAssertEqual(result.reason, reason)
            XCTAssertEqual(result.exceptionID, exception)
            if exception != nil { XCTAssertEqual(result.alternatives, [exceptional]) }
        }
        let singular = try writing.checkSpellingConvention(
            rule, on: "catx", unitPositions: [3], context: .init(entryID: "CAT", features: ["number": .specified("sg")]),
            alignment: aligned("catx", units: [3], segments: 3..<4), in: language
        )
        XCTAssertEqual(singular.reason, .conditionMismatch(["number"]))
        XCTAssertNil(singular.exceptionID)
    }

    func testExplicitSilenceAndOmittedAlignmentHaveDifferentResults() throws {
        let (language, writing) = try fixture()
        let rule = convention(id: "silent-k", entryIDs: ["KNEE"], conditions: [:],
                              alternatives: [.init(unitTexts: ["k"], target: .silent)])
        let context = Context(entryID: "KNEE")
        let silent = Alignment(languageID: language.id, linkID: "knee", groups: [.init(unitPositions: [0], target: .silent)])
        let evidence = try writing.checkSpellingConvention(rule, on: "knee", unitPositions: [0], context: context,
                                                           alignment: silent, in: language)
        XCTAssertEqual(evidence.outcome, .fits)
        XCTAssertEqual(evidence.observed, .silent)

        let absent = try writing.checkSpellingConvention(rule, on: "knee", unitPositions: [0], context: context, in: language)
        XCTAssertEqual(absent.outcome, .insufficientInformation)
        XCTAssertEqual(absent.reason, .missingAlignment([0]))
        XCTAssertNil(absent.observed)

        let spoken = try writing.checkSpellingConvention(rule, on: "knee", unitPositions: [0], context: context,
                                                         alignment: aligned("knee", units: [0], segments: 0..<1), in: language)
        XCTAssertEqual(spoken.outcome, .conflicts)
        XCTAssertEqual(spoken.observed, .segments(["n"]))
    }

    func testJointLinkCanUseItsExplicitSpeechButReadingOnlyLinkCannot() throws {
        let (language, original) = try fixture()
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [])
        let phrase = try PhonologicalPhrase(id: "speech", forms: ["cats"], boundaries: [])
        let prepared = PreparedGrammaticalReading(id: "reading", languageID: language.id, phrase: phrase,
                                                  words: [.init(id: "noun")], morphemes: [
            .init(id: "stem-use", morphemeID: "stem", grammaticalWordID: "noun", spans: [.init(wordIndex: 0, segments: 0..<4)])
        ])
        let writing = try WritingDescription(language: language, words: words, systems: original.systems,
                                             readings: [prepared], links: [
            .init(id: "joint", systemID: "latin", spellingID: "cats", spokenFormIDs: ["cats"], grammaticalReadingID: "reading"),
            .init(id: "reading-only", systemID: "latin", spellingID: "cats", grammaticalReadingID: "reading")
        ])
        XCTAssertEqual(writing.links(toReadingID: "reading").map(\.id), ["joint", "reading-only"])
        let rule = convention()
        let joint = try writing.checkSpellingConvention(rule, on: "joint", unitPositions: [3], context: plural("CAT"),
                                                        alignment: aligned("joint", units: [3], segments: 3..<4), in: language)
        XCTAssertEqual(joint.outcome, .fits)
        assertInvalid(["linkID"]) {
            try writing.checkSpellingConvention(rule, on: "reading-only", unitPositions: [3], context: plural("CAT"), in: language)
        }
    }

    func testPartialAndSplitCorrespondencesAreDistinguished() throws {
        let (language, writing) = try fixture()
        let rule = convention()
        let first = Group(unitPositions: [3], target: .segments([span("buses", segments: 3..<4)]))
        let second = Group(unitPositions: [4], target: .segments([span("buses", segments: 4..<5)]))
        let cases: [([Group], Check.Outcome, Check.Reason)] = [
            ([first], .insufficientInformation, .missingAlignment([4])),
            ([first, second], .conflicts, .alignmentGroupMismatch)
        ]
        try cases.forEach { groups, outcome, reason in
            let supplied = Alignment(languageID: language.id, linkID: "buses", groups: groups)
            let result = try writing.checkSpellingConvention(rule, on: "buses", unitPositions: [3, 4], context: plural("BUS"),
                                                            alignment: supplied, in: language)
            XCTAssertEqual(result.outcome, outcome)
            XCTAssertEqual(result.reason, reason)
            XCTAssertNil(result.observed)
        }
    }

    func testPluralConventionAcceptsCatsAndBusesAndRejectsBussForBUS() throws {
        let (language, writing) = try fixture()
        let rule = convention(entryIDs: ["BUS", "CAT"])
        let rows: [(String, String, [Int], Range<Int>, Check.Outcome, Check.Reason, [Phoneme.ID])] = [
            ("cats", "CAT", [3], 3..<4, .fits, .matchesAlternative(0), ["s"]),
            ("buses", "BUS", [3, 4], 3..<5, .fits, .matchesAlternative(1), ["ɪ", "z"]),
            ("buss", "BUS", [3], 3..<5, .conflicts, .correspondenceMismatch, ["ɪ", "z"])
        ]
        try rows.forEach { link, entry, positions, range, outcome, reason, phonemes in
            let context = plural(entry)
            let result = try writing.checkSpellingConvention(rule, on: link, unitPositions: positions, context: context,
                                                            alignment: aligned(link, units: positions, segments: range), in: language)
            XCTAssertEqual(result.link.id, link)
            XCTAssertEqual(result.context, context)
            XCTAssertEqual(result.conventionID, rule.id)
            XCTAssertEqual(result.outcome, outcome)
            XCTAssertEqual(result.reason, reason)
            XCTAssertEqual(result.observed, .segments(phonemes))
        }
    }

    func testRejectsMalformedConventionsAndExceptionsAtAuthoredFields() throws {
        let (language, writing) = try fixture(includeInventedVariants: true)
        let regular = Alternative(unitTexts: ["s"], target: .segments(["s"]))
        let ex = Convention.Exception(id: "one", entryID: "CAT", linkID: "catx", alternatives: [regular])
        let conflicting = Convention.Exception(id: "two", entryID: "CAT", linkID: "catx", alternatives: [regular])
        let cases: [(Convention, [String])] = [
            (convention(systemID: "missing"), ["systemID"]),
            (convention(conditions: ["number": ""]), ["conditions", "number"]),
            (convention(alternatives: []), ["alternatives"]),
            (convention(alternatives: [regular, regular]), ["alternatives", "1"]),
            (convention(alternatives: [.init(unitTexts: [], target: .silent)]), ["alternatives", "0", "unitTexts"]),
            (convention(alternatives: [.init(unitTexts: ["?"], target: .silent)]), ["alternatives", "0", "unitTexts", "0"]),
            (convention(alternatives: [.init(unitTexts: ["s"], target: .segments([]))]), ["alternatives", "0", "target"]),
            (convention(alternatives: [.init(unitTexts: ["s"], target: .segments(["missing"]))]),
             ["alternatives", "0", "target", "phonemeIDs", "0"]),
            (convention(entryIDs: ["BUS"], exceptions: [ex]), ["exceptions", "0", "entryID"]),
            (convention(exceptions: [.init(id: "foreign", entryID: "CAT", linkID: "other-system", alternatives: [regular])]),
             ["exceptions", "0", "linkID"]),
            (convention(exceptions: [ex, ex]), ["exceptions", "1", "id"]),
            (convention(exceptions: [ex, conflicting]), ["exceptions", "1", "linkID"])
        ]
        cases.forEach { rule, path in
            assertInvalid(["convention"] + path) {
                try writing.checkSpellingConvention(rule, on: "cats", unitPositions: [3], context: plural("CAT"), in: language)
            }
        }
    }

    func testRepeatedSpokenOccurrencesAndWrittenPositionsRemainDistinct() throws {
        let (language, writing) = try fixture()
        let rule = convention(alternatives: [.init(unitTexts: ["s", "s"], target: .segments(["s", "s"]))])
        let evidence = Alignment(languageID: language.id, linkID: "repeated", groups: [
            .init(unitPositions: [7, 3], target: .segments([
                span("repeated", formIndex: 1, segments: 3..<4), span("repeated", segments: 3..<4)
            ]))
        ])
        let result = try writing.checkSpellingConvention(rule, on: "repeated", unitPositions: [7, 3], context: plural("CAT"),
                                                         alignment: evidence, in: language)
        XCTAssertEqual(result.outcome, .fits)
        XCTAssertEqual(result.unitPositions, [3, 7])
        XCTAssertEqual(result.unitTexts, ["s", "s"])
        XCTAssertEqual(result.observed, .segments(["s", "s"]))
    }

    func testUnicodeUnitTextsCompareCanonicallyWithoutReversingLogicalOrder() throws {
        let (language, _) = try fixture()
        let system = WritingSystem(id: "rtl", direction: .rightToLeft, units: [
            .init(id: "accented", text: "e\u{0301}"), .init(id: "s", text: "s")
        ], spellings: [.init(id: "sample", text: "és", unitIDs: ["accented", "s"])])
        let writing = try WritingDescription(language: language, systems: [system], links: [
            .init(id: "sample", systemID: system.id, spellingID: "sample", spokenFormIDs: ["buses"])
        ])
        let rule = convention(systemID: system.id, alternatives: [
            .init(unitTexts: ["é", "s"], target: .segments(["ɪ", "z"]))
        ])
        let evidence = Alignment(languageID: language.id, linkID: "sample", groups: [
            .init(unitPositions: [1, 0], target: .segments([
                span("sample", segments: 4..<5), span("sample", segments: 3..<4)
            ]))
        ])
        let result = try writing.checkSpellingConvention(rule, on: "sample", unitPositions: [1, 0], context: plural("BUS"),
                                                         alignment: evidence, in: language)
        XCTAssertEqual(result.outcome, .fits)
        XCTAssertEqual(result.observed, .segments(["ɪ", "z"]))
        XCTAssertEqual(result.unitPositions, [0, 1])
        XCTAssertEqual(result.unitTexts.first?.unicodeScalars.map(\.value), [0x65, 0x301])
    }

    func testWrongLinkAndMalformedCoordinatesThrowBeforeCheckingScope() throws {
        let (language, writing) = try fixture()
        let rule = convention()
        let context = plural("CAT")
        assertInvalid(["alignment", "linkID"]) {
            try writing.checkSpellingConvention(rule, on: "cats", unitPositions: [3], context: context,
                                                 alignment: aligned("buss", units: [3], segments: 3..<5), in: language)
        }
        assertInvalid(["alignment", "groups", "0", "target", "spans", "0", "segments"]) {
            try writing.checkSpellingConvention(rule, on: "cats", unitPositions: [3], context: .init(),
                                                 alignment: aligned("cats", units: [3], segments: 3..<5), in: language)
        }
        assertInvalid(["unitPositions", "1"]) {
            try writing.checkSpellingConvention(rule, on: "cats", unitPositions: [3, 3], context: context, in: language)
        }
        assertInvalid(["context", "entryID"]) {
            try writing.checkSpellingConvention(rule, on: "cats", unitPositions: [3], context: plural(""), in: language)
        }
        assertInvalid(["convention", "languageID"]) {
            try writing.checkSpellingConvention(convention(languageID: "foreign"), on: "cats", unitPositions: [3],
                                                 context: context, in: language)
        }
        let outside = try writing.checkSpellingConvention(rule, on: "other-system", unitPositions: [3], context: context, in: language)
        XCTAssertEqual(outside.outcome, .notApplicable)
        XCTAssertEqual(outside.reason, .systemMismatch)
    }
}

private extension SpellingConventionTests {
    typealias Alignment = WritingDescription.SpellingAlignment
    typealias Alternative = Convention.Alternative
    typealias Check = WritingDescription.SpellingConventionCheck
    typealias Context = Convention.Context
    typealias Convention = WritingDescription.SpellingConvention
    typealias Group = Alignment.Group

    static let regularAlternatives: [Alternative] = [
        .init(unitTexts: ["s"], target: .segments(["s"])),
        .init(unitTexts: ["e", "s"], target: .segments(["ɪ", "z"]))
    ]

    func aligned(_ link: String, units: [Int], segments: Range<Int>) -> Alignment {
        .init(languageID: "spelling-conventions", linkID: link, groups: [
            .init(unitPositions: units, target: .segments([span(link, segments: segments)]))
        ])
    }

    func assertInvalid(
        _ path: [String], file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Check
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            XCTAssertEqual((error as? WritingDescription.ValidationError)?.path, path, file: file, line: line)
        }
    }

    func convention(
        id: String = "plural", languageID: String = "spelling-conventions", systemID: String = "latin", entryIDs: Set<String>? = nil,
        conditions: [String: String] = ["number": "pl"], alternatives: [Alternative] = regularAlternatives,
        exceptions: [Convention.Exception] = []
    ) -> Convention {
        .init(id: id, languageID: languageID, systemID: systemID, entryIDs: entryIDs, conditions: conditions,
              alternatives: alternatives, exceptions: exceptions)
    }

    func fixture(includeInventedVariants: Bool = false) throws -> (Language, WritingDescription) {
        // The phoneme IDs identify the fixture segments. The shared fixtures supply placeholder features.
        let phonemes = ["k", "t", "s", "b", "z", "n"].map(PhonemeFixture.consonant(id:)) +
            ["æ", "ʌ", "ɪ", "iː"].map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        let cats = try PhonologicalForm(id: "cats", syllables: [.init(coda: ["t", "s"], nucleus: ["æ"], onset: ["k"], stress: .primary)])
        let buses = try PhonologicalForm(id: "buses", syllables: [
            .init(coda: ["s"], nucleus: ["ʌ"], onset: ["b"], stress: .primary),
            .init(coda: ["z"], nucleus: ["ɪ"], stress: .unannotated)
        ])
        let knee = try PhonologicalForm(id: "knee", syllables: [.init(nucleus: ["iː"], onset: ["n"], stress: .primary)])
        let language = try Language(id: "spelling-conventions", name: "Spelling convention controls",
                                    phonologicalForms: [cats.id: cats, buses.id: buses, knee.id: knee], phonology: phonology)
        let units = ["c", "a", "t", "s", "b", "u", "e", "z", "x", "k", "n"].map { WritingSystem.Unit(id: $0, text: $0) }
        let variants = includeInventedVariants ? ["catz", "catx"] : []
        let spellings = (["cats", "buses", "buss", "catscats", "knee"] + variants).map { text in
            WritingSystem.Spelling(id: text, text: text, unitIDs: text.map(String.init))
        }
        let system = WritingSystem(id: "latin", units: units, spellings: spellings)
        let other = WritingSystem(id: "other", units: units, spellings: [spellings[0]])
        let links: [WritingDescription.Link] = [
            .init(id: "cats", systemID: system.id, spellingID: "cats", spokenFormIDs: ["cats"]),
            .init(id: "buses", systemID: system.id, spellingID: "buses", spokenFormIDs: ["buses"]),
            .init(id: "buss", systemID: system.id, spellingID: "buss", spokenFormIDs: ["buses"]),
            .init(id: "repeated", systemID: system.id, spellingID: "catscats", spokenFormIDs: ["cats", "cats"]),
            .init(id: "knee", systemID: system.id, spellingID: "knee", spokenFormIDs: ["knee"]),
            .init(id: "other-system", systemID: other.id, spellingID: "cats", spokenFormIDs: ["cats"])
        ]
        let variantLinks: [WritingDescription.Link] = includeInventedVariants ? [
            .init(id: "catz", systemID: system.id, spellingID: "catz", spokenFormIDs: ["cats"]),
            .init(id: "catx", systemID: system.id, spellingID: "catx", spokenFormIDs: ["cats"]),
            .init(id: "other-x", systemID: system.id, spellingID: "catx", spokenFormIDs: ["cats"])
        ] : []
        return (language, try WritingDescription(language: language, systems: [system, other], links: links + variantLinks))
    }

    func plural(_ entry: String?) -> Context {
        .init(entryID: entry, features: ["number": .specified("pl")])
    }

    func span(_ link: String, formIndex: Int = 0, segments: Range<Int>) -> Alignment.SegmentSpan {
        .init(linkID: link, formIndex: formIndex, segments: segments)
    }
}
