import Foundation
import LingvaKit
import XCTest

final class SavedSpellingTests: XCTestCase {
    func testStoredArabicMarksFollowLogicalUnitPositions() throws {
        let fixture = try SavedSpellingFixture.singleReading(
            linkID: "bab", text: "بَاب", units: ["ب", "َ", "ا", "ب"], direction: .rightToLeft,
            syllable: .init(coda: ["b"], nucleus: ["aː"], onset: ["b"], stress: .primary)
        )
        let convention = fixture.convention("marked-vowel", texts: ["َ", "ا"], phonemes: ["aː"])
        let alignment = fixture.readingAlignment(linkID: "bab", wordID: "token", units: [2, 1], segments: 1..<2)
        let entry = try fixture.makeEntry(conventions: [convention], alignments: [alignment])

        try withReopened(entry) { reopened in
            let writing = try XCTUnwrap(reopened.description?.writing)
            XCTAssertEqual(writing.systems.first?.direction, .rightToLeft)
            XCTAssertEqual(writing.alignments.first?.alignment.groups.first?.unitPositions, [2, 1])

            let result = try check("marked-vowel", entry: reopened, linkID: "bab", wordID: "token", positions: [2, 1])
            XCTAssertEqual(result.readingID, "reading-bab")
            XCTAssertEqual(result.check.link.id, "bab")
            XCTAssertEqual(result.check.reason, .matchesAlternative(0))
            XCTAssertEqual(result.check.unitPositions, [1, 2])
            XCTAssertEqual(result.check.unitTexts.flatMap { $0.unicodeScalars.map(\.value) }, [0x064E, 0x0627])
            XCTAssertEqual(result.check.observed, .segments(["aː"]))
            XCTAssertNil(result.check.link.spokenFormIDs)
        }
    }

    func testStoredDirectRulesUseSuppliedContextAndRetainOrderedExceptions() throws {
        let fixture = try SavedSpellingFixture.plurals()
        let regular: [SavedSpellingFixture.Convention.Alternative] = [
            .init(unitTexts: ["s"], target: .segments(["s"])),
            .init(unitTexts: ["e", "s"], target: .segments(["ɪ", "z"]))
        ]
        let local: [SavedSpellingFixture.Convention.Alternative] = [
            .init(unitTexts: ["x"], target: .silent), .init(unitTexts: ["x"], target: .segments(["s"]))
        ]
        let convention = SavedSpellingFixture.Convention(
            id: "plural", languageID: fixture.language.id, systemID: fixture.system.id,
            entryIDs: ["CAT", "BUS"], conditions: ["number": "pl"], alternatives: regular, exceptions: [
                .init(id: "local-x", entryID: "CAT", linkID: "catx", alternatives: local)
            ]
        )
        let alignments = [
            fixture.directAlignment(linkID: "cats", units: [3], segments: 3..<4),
            fixture.directAlignment(linkID: "buses", units: [3, 4], segments: 3..<5),
            fixture.directAlignment(linkID: "buss", units: [3], segments: 3..<5),
            fixture.directAlignment(linkID: "catx", units: [3], segments: 3..<4)
        ]
        let entry = try fixture.makeEntry(conventions: [convention], alignments: alignments)

        try withReopened(entry) { reopened in
            let writing = try XCTUnwrap(reopened.description?.writing)
            XCTAssertNil(reopened.description?.words)
            XCTAssertTrue(writing.readings.isEmpty)
            let cases: [(String, [Int], String, WritingDescription.SpellingConventionCheck.Reason)] = [
                ("cats", [3], "CAT", .matchesAlternative(0)),
                ("buses", [3, 4], "BUS", .matchesAlternative(1)),
                ("buss", [3], "BUS", .correspondenceMismatch),
                ("catx", [3], "CAT", .matchesAlternative(1)),
                ("catx", [3], "BUS", .correspondenceMismatch)
            ]
            try cases.forEach { link, positions, entryID, reason in
                let context = SavedSpellingFixture.Convention.Context(entryID: entryID, features: ["number": .specified("pl")])
                let result = try writing.checkStoredSpellingConvention(
                    convention.id, on: link, unitPositions: positions, context: context, in: reopened.language
                )
                XCTAssertEqual(result.context, context)
                XCTAssertEqual(result.reason, reason)
                let usesException = link == "catx" && entryID == "CAT"
                XCTAssertEqual(result.exceptionID, usesException ? "local-x" : nil)
                XCTAssertEqual(result.alternatives, usesException ? local : regular)
            }

            let result = try writing.checkStoredSpellingConvention(
                convention.id, on: "cats", unitPositions: [3], context: .init(entryID: "CAT"), in: reopened.language
            )
            XCTAssertEqual(result.reason, .unresolvedConditions(["number"]))
            let adHoc = try writing.checkSpellingConvention(
                convention, on: "cats", unitPositions: [3], context: .init(entryID: "CAT", features: ["number": .specified("pl")]),
                in: reopened.language
            )
            XCTAssertEqual(adHoc.reason, .missingAlignment([3]))
        }
    }

    func testStoredManyJointLinksKeepLateAlignmentsScoped() throws {
        let fixture = try SavedSpellingFixture.read()
        let reading = try XCTUnwrap(fixture.readings.first { $0.id == "mixed" })
        let repeated = try XCTUnwrap(fixture.system.spellings.first { $0.id == "repeated" })
        let unitIDs = try XCTUnwrap(repeated.unitIDs)
        // The numeric suffixes distinguish the test spellings while leaving the aligned groups unchanged.
        let digitUnits = (0..<10).map { WritingSystem.Unit(id: String($0), text: String($0)) }
        let spellings = (0..<240).map { index in
            WritingSystem.Spelling(id: "joint-\(index)", text: "\(repeated.text) \(index)",
                                   unitIDs: unitIDs + [" "] + String(index).map(String.init))
        }
        let system = WritingSystem(id: fixture.system.id, units: fixture.system.units + digitUnits, spellings: spellings)
        let links = spellings.map { spelling in
            SavedSpellingFixture.Link(id: spelling.id, systemID: system.id, spellingID: spelling.id,
                                      spokenFormIDs: reading.phrase.forms, grammaticalReadingID: reading.id)
        }
        let manyLinks = SavedSpellingFixture(claims: fixture.claims, language: fixture.language, links: links,
                                             readings: [reading], system: system, words: fixture.words)
        let convention = manyLinks.convention("shared-vowel", texts: ["ea"], phonemes: ["ɛ"])
        let alignments = links.flatMap { link in
            [
                manyLinks.directAlignment(linkID: link.id, units: [1], segments: 1..<2),
                manyLinks.readingAlignment(linkID: link.id, wordID: "second", units: [5], formIndex: 1, segments: 1..<2)
            ]
        }
        let entry = try manyLinks.makeEntry(conventions: [convention], alignments: alignments)
        let lastLink = try XCTUnwrap(links.last)
        let lastAlignment = String(alignments.count - 1)

        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("joint-links.json")
            let bytes = try Schema26TestDocument.save([entry], at: url, version: 29)
            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries, [entry])
            let loaded = try XCTUnwrap(reopened.entries.first)
            let writing = try XCTUnwrap(loaded.description?.writing)
            XCTAssertEqual(writing.links, links)
            XCTAssertEqual(writing.alignments.suffix(2), alignments.suffix(2))
            let direct = try writing.checkStoredSpellingConvention(
                convention.id, on: lastLink.id, unitPositions: [1], context: .init(), in: loaded.language
            )
            XCTAssertEqual(direct.reason, .matchesAlternative(0))
            let selected = try check(convention.id, entry: loaded, linkID: lastLink.id, wordID: "second", positions: [5])
            XCTAssertEqual(selected.readingID, reading.id)
            XCTAssertEqual(selected.check.context.features["verb-form"], .specified("participle"))
            XCTAssertEqual(selected.check.reason, .matchesAlternative(0))
            let missing = try check(convention.id, entry: loaded, linkID: lastLink.id, wordID: "second", positions: [1])
            XCTAssertEqual(missing.check.reason, .missingAlignment([1]))
            try reopened.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)

            let span = ["data", "description", "writing", "alignments", lastAlignment, "groups", "0", "target", "spans", "0"]
            let saved = try Schema26TestDocument.object(from: bytes)
            let damaged = try Schema26TestDocument.replacing(span + ["formIndex"], with: 0, in: saved)
            let badURL = directory.appendingPathComponent("wrong-owner.json")
            try Schema26TestDocument.write(damaged, to: badURL)
            Schema26TestDocument.assertInvalid(badURL, owner: fixture.language.id, path: span + ["segments"],
                                               reason: "outside the selected grammatical word")
        }
    }

    func testStoredMixedAlignmentsPreserveTwoWordScopesOnOneLink() throws {
        let fixture = try SavedSpellingFixture.read()
        let convention = fixture.convention("shared-vowel", texts: ["ea"], phonemes: ["ɛ"])
        let left = fixture.readingAlignment(linkID: "mixed", wordID: "first", units: [1], segments: 1..<2)
        let right = fixture.readingAlignment(linkID: "mixed", wordID: "second", units: [5], formIndex: 1, segments: 1..<2)
        let entry = try fixture.makeEntry(conventions: [convention], alignments: [left, right])

        try withReopened(entry) { reopened in
            let description = try XCTUnwrap(reopened.description)
            XCTAssertEqual(description.wholeFormsByReadingID["mixed"]?.first?.spokenPositions.map(\.wordIndex), [1])
            XCTAssertEqual(description.writing?.alignments.map(\.target), [left.target, right.target])
            let cases = [("first", 1, 5, "past"), ("second", 5, 1, "participle")]
            try cases.forEach { wordID, ownPosition, otherPosition, use in
                let result = try check("shared-vowel", entry: reopened, linkID: "mixed", wordID: wordID, positions: [ownPosition])
                XCTAssertEqual(result.readingID, "mixed")
                XCTAssertEqual(result.grammaticalWordID, wordID)
                XCTAssertEqual(result.spokenFormIDs, ["red", "red"])
                XCTAssertNil(result.check.link.spokenFormIDs)
                XCTAssertEqual(result.check.context.features["verb-form"], .specified(use))
                XCTAssertEqual(result.check.reason, .matchesAlternative(0))
                let missing = try check("shared-vowel", entry: reopened, linkID: "mixed", wordID: wordID, positions: [otherPosition])
                XCTAssertEqual(missing.check.reason, .missingAlignment([otherPosition]))
            }
        }

        let wrongOwner = fixture.readingAlignment(linkID: "mixed", wordID: "second", units: [5], segments: 1..<2)
        XCTAssertThrowsError(try fixture.makeEntry(conventions: [convention], alignments: [wrongOwner])) { error in
            let failure = error as? WritingDescription.ValidationError
            XCTAssertEqual(failure?.path, ["alignments", "0", "groups", "0", "target", "spans", "0", "segments"])
            XCTAssertTrue(failure?.reason.contains("outside the selected grammatical word") == true)
        }
    }

    func testStoredReadUsesKeepJointTargetsAndReadingOnlyExceptionSeparate() throws {
        let fixture = try SavedSpellingFixture.read()
        let ruleIDs = ["base", "past", "participle"]
        let rules = zip(ruleIDs, ["iː", "ɛ", "ɛ"]).map { id, vowel in
            fixture.convention(id, texts: ["ea"], phonemes: [vowel], conditions: ["verb-form": id])
        }
        let baseAlternative = SavedSpellingFixture.Convention.Alternative(unitTexts: ["ea"], target: .segments(["iː"]))
        let markedAlternative = SavedSpellingFixture.Convention.Alternative(unitTexts: ["ea"], target: .segments(["ɛ"]))
        let silentAlternative = SavedSpellingFixture.Convention.Alternative(unitTexts: ["ea"], target: .silent)
        let edition = SavedSpellingFixture.Convention(
            id: "edition", languageID: fixture.language.id, systemID: fixture.system.id, entryIDs: ["read"],
            alternatives: [baseAlternative], exceptions: [
                .init(id: "reading-only-mark", entryID: "read", linkID: "past", alternatives: [silentAlternative, markedAlternative])
            ]
        )
        let readingAlignments = ruleIDs.map { id in
            fixture.readingAlignment(linkID: id, wordID: "verb", units: [1], segments: 1..<2)
        }
        let direct = fixture.storedAlignment(linkID: "base", target: .direct, groups: [
            .init(unitPositions: [1], target: .silent)
        ])
        let entry = try fixture.makeEntry(conventions: rules + [edition], alignments: readingAlignments + [direct])

        try withReopened(entry) { reopened in
            let writing = try XCTUnwrap(reopened.description?.writing)
            let results = try ruleIDs.map { id in
                try check(id, entry: reopened, linkID: id, wordID: "verb", positions: [1])
            }
            XCTAssertEqual(results.map(\.readingID), ruleIDs)
            XCTAssertEqual(results.map(\.grammaticalWordID), ["verb", "verb", "verb"])
            XCTAssertEqual(results.map(\.spokenFormIDs), [["riːd"], ["red"], ["red"]])
            XCTAssertEqual(results.map(\.check.link.spokenFormIDs), [["riːd"], nil, nil])
            XCTAssertEqual(results.map(\.check.reason), [.matchesAlternative(0), .matchesAlternative(0), .matchesAlternative(0)])
            XCTAssertEqual(results.map { $0.check.context.features["verb-form"] }, ruleIDs.map { .specified($0) })
            let outside = try check("past", entry: reopened, linkID: "participle", wordID: "verb", positions: [1])
            XCTAssertEqual(outside.check.reason, .conditionMismatch(["verb-form"]))

            let past = try check(edition.id, entry: reopened, linkID: "past", wordID: "verb", positions: [1])
            XCTAssertEqual(past.check.exceptionID, "reading-only-mark")
            XCTAssertEqual(past.check.alternatives, [silentAlternative, markedAlternative])
            XCTAssertEqual(past.check.reason, .matchesAlternative(1))
            let participle = try check(edition.id, entry: reopened, linkID: "participle", wordID: "verb", positions: [1])
            XCTAssertNil(participle.check.exceptionID)
            XCTAssertEqual(participle.check.observed, past.check.observed)
            XCTAssertEqual(participle.check.reason, .correspondenceMismatch)

            let directResult = try writing.checkStoredSpellingConvention(
                edition.id, on: "base", unitPositions: [1], context: .init(entryID: "read"), in: reopened.language
            )
            XCTAssertEqual(directResult.observed, .silent)
            XCTAssertEqual(directResult.reason, .correspondenceMismatch)
            let readingResult = try check(edition.id, entry: reopened, linkID: "base", wordID: "verb", positions: [1])
            XCTAssertEqual(readingResult.check.observed, .segments(["iː"]))
            XCTAssertEqual(readingResult.check.reason, .matchesAlternative(0))
            XCTAssertThrowsError(try writing.checkStoredSpellingConvention(
                edition.id, on: "past", unitPositions: [1], context: .init(entryID: "read"), in: reopened.language
            ))
        }

        let missingExceptionLink = fixture.removingLink("past")
        XCTAssertThrowsError(try missingExceptionLink.makeEntry(conventions: [edition], alignments: [])) { error in
            let failure = error as? WritingDescription.ValidationError
            XCTAssertEqual(failure?.path, ["conventions", "0", "exceptions", "0", "linkID"])
        }
    }

    func testStoredSilentKIsDistinctFromOmittedAndRepeatedWrittenPositions() throws {
        let fixture = try SavedSpellingFixture.singleReading(
            linkID: "knee", text: "knee", units: ["k", "n", "e", "e"], direction: .leftToRight,
            syllable: .init(nucleus: ["iː"], onset: ["n"], stress: .primary)
        )
        let silent = SavedSpellingFixture.Convention(
            id: "silent-k", languageID: fixture.language.id, systemID: fixture.system.id,
            alternatives: [.init(unitTexts: ["k"], target: .silent)]
        )
        let repeated = fixture.convention("final-vowel", texts: ["e"], phonemes: ["iː"])
        let vowelGroup = SavedSpellingFixture.Alignment.Group(unitPositions: [3], target: .segments([
            .init(linkID: "knee", formIndex: 0, segments: 1..<2)
        ]))
        let silentGroup = SavedSpellingFixture.Alignment.Group(unitPositions: [0], target: .silent)
        let target = SavedSpellingFixture.StoredAlignment.Target.reading(readingID: "reading-knee", grammaticalWordID: "token")

        try [false, true].forEach { includesSilence in
            let groups = includesSilence ? [silentGroup, vowelGroup] : [vowelGroup]
            let alignment = fixture.storedAlignment(linkID: "knee", target: target, groups: groups)
            let entry = try fixture.makeEntry(conventions: [silent, repeated], alignments: [alignment])
            try withReopened(entry) { reopened in
                let first = try check(silent.id, entry: reopened, linkID: "knee", wordID: "token", positions: [0])
                XCTAssertEqual(first.check.reason, includesSilence ? .matchesAlternative(0) : .missingAlignment([0]))
                XCTAssertEqual(first.check.observed, includesSilence ? .silent : nil)
                let omitted = try check(repeated.id, entry: reopened, linkID: "knee", wordID: "token", positions: [2])
                let last = try check(repeated.id, entry: reopened, linkID: "knee", wordID: "token", positions: [3])
                XCTAssertEqual(omitted.check.reason, .missingAlignment([2]))
                XCTAssertEqual(last.check.reason, .matchesAlternative(0))
                XCTAssertNil(last.check.link.spokenFormIDs)
            }
        }
    }
}

private extension SavedSpellingTests {
    func check(
        _ conventionID: String, entry: LanguageConfiguration.Entry, linkID: String, wordID: String, positions: [Int]
    ) throws -> WritingDescription.ReadingSpellingConventionCheck {
        let description = try XCTUnwrap(entry.description)
        return try description.checkStoredReadingSpellingConvention(
            conventionID, on: linkID, grammaticalWordID: wordID, unitPositions: positions, in: entry.language
        )
    }

    func withReopened(
        _ entry: LanguageConfiguration.Entry, verify: (LanguageConfiguration.Entry) throws -> Void
    ) throws {
        try verify(entry)
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("spelling.json")
            let bytes = try Schema26TestDocument.save([entry], at: url, version: 29)
            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries, [entry])
            try verify(XCTUnwrap(reopened.entries.first))
            try reopened.save(to: url)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }
}

struct SavedSpellingFixture {
    typealias Alignment = WritingDescription.SpellingAlignment
    typealias Convention = WritingDescription.SpellingConvention
    typealias Link = WritingDescription.Link
    typealias Reading = PreparedGrammaticalReading
    typealias StoredAlignment = WritingDescription.StoredAlignment

    let claims: [String: [WordStructure.WholeFormCoverage]]
    let language: Language
    let links: [Link]
    let readings: [Reading]
    let system: WritingSystem
    let words: WordStructure?
}

extension SavedSpellingFixture {
    static func plurals() throws -> Self {
        let cat = try PhonologicalForm(
            id: "cats", syllables: [.init(coda: ["t", "s"], nucleus: ["æ"], onset: ["k"], stress: .primary)]
        )
        let bus = try PhonologicalForm(id: "buses", syllables: [
            .init(coda: ["s"], nucleus: ["ʌ"], onset: ["b"], stress: .primary),
            .init(coda: ["z"], nucleus: ["ɪ"], stress: .unannotated)
        ])
        let language = try makeLanguage(id: "en-spelling-plural", forms: [cat, bus])
        // catx is a synthetic local spelling. buss is a deliberately conflicting candidate.
        let spellings = ["cats", "buses", "buss", "catx"].map { text in
            WritingSystem.Spelling(id: text, text: text, unitIDs: text.map(String.init))
        }
        let unitTexts = Set(spellings.flatMap { $0.unitIDs ?? [] }).sorted()
        let system = WritingSystem(id: "latin", units: unitTexts.map { .init(id: $0, text: $0) }, spellings: spellings)
        let links = zip(spellings, [cat.id, bus.id, bus.id, cat.id]).map { spelling, form in
            Link(id: spelling.id, systemID: system.id, spellingID: spelling.id, spokenFormIDs: [form])
        }
        return .init(claims: [:], language: language, links: links, readings: [], system: system, words: nil)
    }

    static func read() throws -> Self {
        let base = try PhonologicalForm(
            id: "riːd", syllables: [.init(coda: ["d"], nucleus: ["iː"], onset: ["r"], stress: .primary)]
        )
        let past = try PhonologicalForm(
            id: "red", syllables: [.init(coda: ["d"], nucleus: ["ɛ"], onset: ["r"], stress: .primary)]
        )
        let language = try makeLanguage(id: "en-spelling-read", forms: [base, past])
        let uses = ["base", "past", "participle"]
        let entry = WordEntry.withParadigm(id: "read", senses: [], forms: [
            .init(id: "base", phonologicalFormIDs: [base.id]), .init(id: "shared", phonologicalFormIDs: [past.id])
        ], cells: uses.map { use in
            .init(id: use, values: ["verb-form": use], formIDs: [use == "base" ? "base" : "shared"])
        })
        let grammar = try Grammar(languageID: language.id, categories: ["verb-form": Set(uses)], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [entry])
        let single = try uses.map { use in
            let form = use == "base" ? base : past
            let phrase = try PhonologicalPhrase(id: "speech-\(use)", forms: [form.id], boundaries: [])
            return Reading(id: use, languageID: language.id, phrase: phrase, words: [
                readWord(id: "verb", use: use)
            ], morphemes: [stem(for: "verb", segments: 0..<3)])
        }
        let repeated = try PhonologicalPhrase(id: "speech-mixed", forms: [past.id, past.id], boundaries: [.word])
        let mixed = Reading(id: "mixed", languageID: language.id, phrase: repeated, words: [
            readWord(id: "first", use: "past"), readWord(id: "second", use: "participle")
        ], morphemes: [stem(for: "first", segments: 0..<3)])
        let claims: [String: [WordStructure.WholeFormCoverage]] = [
            mixed.id: [.init(grammaticalWordID: "second", spokenPositions: [.init(readingID: mixed.id, wordIndex: 1)])]
        ]
        let system = WritingSystem(id: "writing", units: ["r", "ea", "d", " "].map { .init(id: $0, text: $0) }, spellings: [
            .init(id: "read", text: "read", unitIDs: ["r", "ea", "d"]),
            .init(id: "repeated", text: "read read", unitIDs: ["r", "ea", "d", " ", "r", "ea", "d"])
        ])
        let links = single.map { reading in
            Link(id: reading.id, systemID: system.id, spellingID: "read", spokenFormIDs: reading.id == "base" ? reading.phrase.forms : nil,
                 grammaticalReadingID: reading.id)
        } + [.init(id: mixed.id, systemID: system.id, spellingID: "repeated", grammaticalReadingID: mixed.id)]
        return .init(claims: claims, language: language, links: links, readings: single + [mixed], system: system, words: words)
    }

    static func singleReading(
        linkID: String, text: String, units: [String], direction: WritingSystem.Direction, syllable: Syllable
    ) throws -> Self {
        let form = try PhonologicalForm(id: linkID, syllables: [syllable])
        let language = try makeLanguage(id: "spelling-\(linkID)", forms: [form])
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [])
        let phrase = try PhonologicalPhrase(id: "speech-\(linkID)", forms: [form.id], boundaries: [])
        let count = syllable.onset.count + syllable.nucleus.count + syllable.coda.count
        let reading = Reading(id: "reading-\(linkID)", languageID: language.id, phrase: phrase, words: [.init(id: "token")], morphemes: [
            stem(for: "token", segments: 0..<count)
        ])
        let system = WritingSystem(id: "writing", direction: direction, units: Set(units).sorted().map { .init(id: $0, text: $0) },
                                   spellings: [.init(id: linkID, text: text, unitIDs: units)])
        let links: [Link] = [.init(id: linkID, systemID: system.id, spellingID: linkID, grammaticalReadingID: reading.id)]
        return .init(claims: [:], language: language, links: links, readings: [reading], system: system, words: words)
    }

    func convention(_ id: String, texts: [String], phonemes: [String], conditions: [String: String] = [:]) -> Convention {
        .init(id: id, languageID: language.id, systemID: system.id, conditions: conditions,
              alternatives: [.init(unitTexts: texts, target: .segments(phonemes))])
    }

    func directAlignment(linkID: String, units: [Int], segments: Range<Int>) -> StoredAlignment {
        storedAlignment(linkID: linkID, target: .direct, groups: [
            .init(unitPositions: units, target: .segments([.init(linkID: linkID, formIndex: 0, segments: segments)]))
        ])
    }

    func makeEntry(conventions: [Convention], alignments: [StoredAlignment]) throws -> LanguageConfiguration.Entry {
        let writing = try WritingDescription.withSpellingEvidence(
            language: language, words: words, systems: [system], readings: readings, links: links,
            wholeFormsByReadingID: claims, conventions: conventions, alignments: alignments
        )
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, words: words, readings: readings, writing: writing, wholeFormsByReadingID: claims
        )
        return try .init(language: language, description: description)
    }

    func readingAlignment(
        linkID: String, wordID: String, units: [Int], formIndex: Int = 0, segments: Range<Int>
    ) -> StoredAlignment {
        let readingID = links.first { $0.id == linkID }?.grammaticalReadingID ?? linkID
        return storedAlignment(linkID: linkID, target: .reading(readingID: readingID, grammaticalWordID: wordID), groups: [
            .init(unitPositions: units, target: .segments([.init(linkID: linkID, formIndex: formIndex, segments: segments)]))
        ])
    }

    func removingLink(_ linkID: String) -> Self {
        .init(claims: claims, language: language, links: links.filter { $0.id != linkID }, readings: readings, system: system, words: words)
    }

    func storedAlignment(linkID: String, target: StoredAlignment.Target, groups: [Alignment.Group]) -> StoredAlignment {
        .init(alignment: .init(languageID: language.id, linkID: linkID, groups: groups), target: target)
    }
}

private extension SavedSpellingFixture {
    static func makeLanguage(id: String, forms: [PhonologicalForm]) throws -> Language {
        // These phoneme features serve as placeholders. The tests compare the underlying IDs.
        let syllables = forms.flatMap(\.syllables)
        let vowelIDs = Set(syllables.flatMap(\.nucleus))
        let consonantIDs = Set(syllables.flatMap { $0.onset + $0.coda })
        let vowel = Vowel(initialQuality: .init(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))
        let consonant = Consonant(manner: .stop, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let phonemes = vowelIDs.map {
            Phoneme(id: $0, kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .unmarked)
        } + consonantIDs.map {
            Phoneme(id: $0, kind: .consonant(consonant), phonation: .voiceless, nasality: .oral, quantity: .unmarked)
        }
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }))
        return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                            phonology: phonology)
    }

    static func readWord(id: String, use: String) -> Reading.Word {
        .withLexicalReference(id: id, reference: .selectingCell(entryID: "read", cellID: use, formID: use == "base" ? "base" : "shared"))
    }

    static func stem(for wordID: String, segments: Range<Int>) -> Reading.MorphemeOccurrence {
        .init(id: "\(wordID)-stem", morphemeID: "stem", grammaticalWordID: wordID, spans: [.init(wordIndex: 0, segments: segments)])
    }
}
