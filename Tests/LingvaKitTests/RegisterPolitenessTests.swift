import LingvaKit
import XCTest

final class RegisterPolitenessTests: XCTestCase {
    func testEntryConditionsPreserveUnspecifiedFormAndSense() throws {
        let clauses = try japanese()
        let reading = try japaneseReading(formID: nil, senseID: nil)
        let condition = UsageCondition(languageID: "ja", entryID: "eat", requirements: [
            .init(.register, allowedValues: ["conversation", "service dialogue"])
        ])
        let result = try clauses.checkUsage(condition, for: "verb", context: .init(register: "conversation"), in: reading)
        XCTAssertEqual(result.outcome, .fits)
        XCTAssertEqual(result.entry.id, "eat")
        XCTAssertNil(result.form)
        XCTAssertNil(result.sense)
        XCTAssertTrue(result.participants.isEmpty)
        assertInvalid(["condition", "formID"], "form differs from the occurrence's selection") {
            try clauses.checkUsage(japaneseCondition("食べる", dimensions: []), for: "verb", context: .init(), in: reading)
        }
    }

    func testFamiliarGermanAddressRequiresTheSuppliedCount() throws {
        let clauses = try german()
        let rows: [(String, String, String)] = [("du", "one", "several"), ("ihr", "several", "one")]
        try rows.forEach { form, fits, conflicts in
            let reading = try germanReading(form)
            let condition = germanCondition(form, style: "familiar", counts: [fits])
            let cases: [(String?, UsageCheck.Outcome)] = [(fits, .fits), (conflicts, .conflicts), (nil, .insufficientInformation)]
            try cases.forEach { count, expected in
                let context = UsageContext(addresseeCount: count, participants: [.addressee: "audience"],
                                           politeness: [.addressee: "familiar"])
                let result = try clauses.checkUsage(condition, for: "address", context: context, in: reading)
                XCTAssertEqual(result.outcome, expected, form)
                XCTAssertEqual(result.requirementChecks.map(\.outcome), [.fits, expected])
                XCTAssertEqual(result.requirementChecks.map(\.observedValue), ["familiar", count])
            }
        }
    }

    func testForeignAndMalformedEvidenceReportsItsAuthoredField() throws {
        let clauses = try japanese()
        let reading = try japaneseReading(formID: "食べます")
        let condition = japaneseCondition("食べます", dimensions: [.addressee])
        UsageContext.Role.allCases.forEach { role in
            assertInvalid(["context", "participants", role.rawValue], "unknown participant in this reading") {
                try clauses.checkUsage(condition, for: "verb", context: .init(participants: [role: "foreign"]), in: reading)
            }
        }
        let invalidContexts: [(UsageContext, [String], String)] = [
            (.init(register: ""), ["context", "register"], "empty register value"),
            (.init(addresseeCount: ""), ["context", "addresseeCount"], "empty addressee count value"),
            (.init(politeness: [.referent: ""]), ["context", "politeness", "referent"], "empty politeness value")
        ]
        invalidContexts.forEach { context, path, reason in
            assertInvalid(path, reason) {
                try clauses.checkUsage(condition, for: "verb", context: context, in: reading)
            }
        }
        let rows: [(UsageCondition, [String], String)] = [
            (.init(languageID: "de", entryID: "eat", formID: "食べます", requirements: []),
             ["condition", "languageID"], "usage condition belongs to another variety"),
            (.init(languageID: "ja", entryID: "foreign", formID: "食べます", requirements: []),
             ["condition", "entryID"], "unknown entry"),
            (.init(languageID: "ja", entryID: "other", formID: "食べます", requirements: []),
             ["condition", "entryID"], "entry differs from the occurrence's selection"),
            (.init(languageID: "ja", entryID: "eat", formID: "foreign", requirements: []),
             ["condition", "formID"], "unknown form on the condition's entry"),
            (japaneseCondition("食べる", dimensions: []),
             ["condition", "formID"], "form differs from the occurrence's selection"),
            (japaneseCondition("食べます", dimensions: [.addressee, .addressee]),
             ["condition", "requirements", "1", "dimension"], "repeated usage dimension"),
            (.init(languageID: "ja", entryID: "eat", requirements: [.init(.register, allowedValues: [])]),
             ["condition", "requirements", "0", "allowedValues"], "supply at least one nonempty value")
        ]
        rows.forEach { input, path, reason in
            assertInvalid(path, reason) {
                try clauses.checkUsage(input, for: "verb", context: .init(), in: reading)
            }
        }
        [("missing", "unknown word occurrence"), ("eater-word", "word occurrence has no selected lexical entry")].forEach { word, reason in
            assertInvalid(["wordID"], reason) {
                try clauses.checkUsage(condition, for: word, context: .init(), in: reading)
            }
        }
    }

    func testInterpretationsResolveParticipantsLocallyWhenIDsAreReused() throws {
        let clauses = try japanese()
        let reading = try japaneseReading(formID: "食べます")
        let alternate = ClauseReading(grammarReading: reading.grammarReading, clauses: reading.clauses, events: reading.events,
                                      participants: [.init(id: "eater"), .init(id: "listener", label: "second listener")])
        let condition = japaneseCondition("食べます", dimensions: [.addressee])
        let context = UsageContext(participants: [.addressee: "listener"], politeness: [.addressee: "polite"])
        let rows: [(ClauseReading, String?)] = [(reading, nil), (alternate, "second listener")]
        try [rows, Array(rows.reversed())].forEach { order in
            try order.forEach { reading, label in
                let result = try clauses.checkUsage(condition, for: "verb", context: context, in: reading)
                XCTAssertEqual(result.participants[.addressee], .init(id: "listener", label: label))
                XCTAssertNil(result.participants[.referent])
                XCTAssertEqual(result.outcome, .fits)
            }
        }
        assertInvalid(["context", "participants", "speaker"], "unknown participant in this reading") {
            try clauses.checkUsage(condition, for: "verb", context: .init(participants: [.speaker: "narrator"]), in: alternate)
        }
    }

    func testJapaneseMarkingsArePositiveAndRoleSpecific() throws {
        let clauses = try japanese()
        let context = UsageContext(
            participants: [.speaker: "narrator", .addressee: "listener", .referent: "eater"],
            politeness: [.addressee: "polite", .referent: "honorific"]
        )
        let rows: [(String, [UsageContext.Role])] = [
            ("食べる", []), ("食べます", [.addressee]), ("召し上がる", [.referent]), ("召し上がります", [.addressee, .referent])
        ]
        try rows.forEach { form, dimensions in
            let reading = try japaneseReading(formID: form)
            let condition = japaneseCondition(form, dimensions: dimensions)
            let result = try clauses.checkUsage(condition, for: "verb", context: context, in: reading)
            XCTAssertEqual(result.condition, condition)
            XCTAssertEqual(result.context, context)
            XCTAssertEqual(result.readingID, reading.grammarReading.id)
            XCTAssertEqual(result.word.id, "verb")
            XCTAssertEqual(result.entry.id, japaneseEntryID(for: form))
            XCTAssertEqual(result.form?.id, form)
            XCTAssertEqual(result.sense, .init(id: "eat", gloss: "eat"))
            XCTAssertEqual(result.participants.mapValues(\.id), [.speaker: "narrator", .addressee: "listener", .referent: "eater"])
            XCTAssertEqual(result.requirementChecks.map(\.requirement.dimension), dimensions.map(UsageCondition.Dimension.politeness))
            XCTAssertEqual(result.requirementChecks.map(\.outcome), dimensions.map { _ in .fits })
            XCTAssertEqual(result.outcome, dimensions.isEmpty ? .unconstrained : .fits)
        }
    }

    func testPoliteSieKeepsCountOpenDespitePluralAgreement() throws {
        let clauses = try german()
        let reading = try germanReading("Sie")
        XCTAssertEqual(reading.grammarReading.words.last?.features["number"]?.value, .specified("plural"))
        let condition = germanCondition("Sie", style: "polite")
        try (["one", "several", nil] as [String?]).forEach { count in
            let context = UsageContext(addresseeCount: count, participants: [.addressee: "audience"],
                                       politeness: [.addressee: "polite"])
            let result = try clauses.checkUsage(condition, for: "address", context: context, in: reading)
            XCTAssertEqual(result.outcome, .fits)
            XCTAssertEqual(result.context.addresseeCount, count)
            XCTAssertEqual(result.participants[.addressee]?.id, "audience")
            XCTAssertEqual(result.requirementChecks.map(\.requirement.dimension), [.politeness(.addressee)])
        }
    }

    func testSameParticipantKeepsDistinctRolesAndMissingEvidence() throws {
        let clauses = try japanese()
        let reading = try japaneseReading(formID: "召し上がります")
        let condition = japaneseCondition("召し上がります", dimensions: [.addressee, .referent], register: true)
        let context = UsageContext(
            register: "service dialogue", participants: [.addressee: "eater", .referent: "eater"],
            politeness: [.addressee: "polite", .referent: "honorific"]
        )
        let checked = try clauses.checkUsage(condition, for: "verb", context: context, in: reading)
        XCTAssertEqual(checked.outcome, .fits)
        XCTAssertEqual(checked.participants.mapValues(\.id), [.addressee: "eater", .referent: "eater"])
        let conflict = UsageContext(register: "conversation", participants: context.participants, politeness: [.addressee: "polite"])
        let mixed = try clauses.checkUsage(condition, for: "verb", context: conflict, in: reading)
        XCTAssertEqual(mixed.outcome, .conflicts)
        XCTAssertEqual(mixed.requirementChecks.map(\.outcome), [.fits, .insufficientInformation, .conflicts])
        XCTAssertNil(mixed.requirementChecks[1].observedValue)
        let registerOnly = try clauses.checkUsage(
            condition, for: "verb", context: .init(register: "conversation", participants: context.participants, politeness: context.politeness),
            in: reading
        )
        XCTAssertEqual(registerOnly.requirementChecks.map(\.outcome), [.fits, .fits, .conflicts])
        let local = UsageContext(register: "service dialogue", politeness: [.addressee: "polite", .referent: "plain"])
        let missingIdentity = try clauses.checkUsage(condition, for: "verb", context: local, in: reading)
        XCTAssertTrue(missingIdentity.participants.isEmpty)
        XCTAssertEqual(missingIdentity.requirementChecks.map(\.outcome), [.fits, .conflicts, .fits])
    }

    func testWholeFormReadingChecksSameOccurrenceWithoutInventingAnalysis() throws {
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        let spoken = try PhonologicalForm(id: "spoken", syllables: [.init(nucleus: ["a"], stress: .unannotated)])
        let language = try Language(id: "ja", name: "Coverage fixture", phonologicalForms: [spoken.id: spoken], phonology: phonology)
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [])
        let wordForm = WordForm(id: "食べます", phonologicalFormIDs: [spoken.id])
        let words = try WordStructure(grammar: grammar, entries: [
            .init(id: "eat", senses: [.init(id: "eat", gloss: "eat")], forms: [wordForm])
        ])
        let clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
        let word = PreparedGrammaticalReading.Word.withLexicalReference(
            id: "verb", reference: .init(entryID: "eat", formID: wordForm.id, senseID: "eat")
        )
        let phrase = try PhonologicalPhrase(id: "phrase", forms: [spoken.id], boundaries: [])
        let prepared = PreparedGrammaticalReading(id: "whole", languageID: language.id, phrase: phrase, words: [word], morphemes: [])
        let reading = ClauseReading(grammarReading: prepared, clauses: [.init(id: "clause", predicateWordID: word.id)],
                                    participants: [.init(id: "listener")], wordOrder: [word.id])
        let claims: [WordStructure.WholeFormCoverage] = [
            .init(grammaticalWordID: word.id, spokenPositions: [.init(readingID: prepared.id, wordIndex: 0)])
        ]
        let result = try clauses.checkUsage(japaneseCondition(wordForm.id, dimensions: [.addressee]), for: word.id,
                                            context: .init(participants: [.addressee: "listener"], politeness: [.addressee: "polite"]),
                                            in: reading, language: language, wholeForms: claims)
        XCTAssertEqual(result.outcome, .fits)
        XCTAssertEqual(result.form, wordForm)
        XCTAssertNil(result.form?.morphemes)
    }
}

private extension RegisterPolitenessTests {
    func assertInvalid(
        _ path: [String], _ reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> UsageCheck
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            let validation = error as? Grammar.ValidationError
            XCTAssertEqual(validation?.path, path, file: file, line: line)
            XCTAssertEqual(validation?.reason, reason, file: file, line: line)
        }
    }

    func german() throws -> ClauseStructure {
        let entries: [WordEntry] = [
            .init(id: "address", senses: [], forms: ["du", "ihr", "Sie"].map { .init(id: $0) })
        ]
        return try structure(languageID: "de", entries: entries, categories: ["number": ["plural"]])
    }

    func germanCondition(_ form: String, style: String, counts: Set<String>? = nil) -> UsageCondition {
        let address: UsageCondition.Requirement = .init(.politeness(.addressee), allowedValues: [style])
        let count = counts.map { UsageCondition.Requirement(.addresseeCount, allowedValues: $0) }
        return .init(languageID: "de", entryID: "address", formID: form, requirements: [address] + [count].compactMap { $0 })
    }

    func germanReading(_ form: String) throws -> ClauseReading {
        let address = PreparedGrammaticalReading.Word.withLexicalReference(id: "address", reference: .init(entryID: "address", formID: form))
        let verb = form == "Sie"
            ? PreparedGrammaticalReading.Word.withFeatures(id: "verb", features: ["number": .init(value: .specified("plural"))])
            : .init(id: "verb")
        let prepared = try prepared(languageID: "de", words: [address, verb])
        return .init(grammarReading: prepared, clauses: [.init(id: "clause", predicateWordID: verb.id,
                                                              arguments: [.init(id: "subject", relationID: "subject", realization: .overt(.word(address.id)))])],
                     participants: [.init(id: "audience")])
    }

    func japanese() throws -> ClauseStructure {
        try structure(languageID: "ja", entries: [
            .init(id: "eat", senses: [.init(id: "eat", gloss: "eat"), .init(id: "subsist", gloss: "make a living")],
                  forms: [.init(id: "食べる"), .init(id: "食べます")]),
            .init(id: "eat-honorific", senses: [.init(id: "eat", gloss: "eat")],
                  forms: [.init(id: "召し上がる"), .init(id: "召し上がります")]),
            .init(id: "other", senses: [], forms: [.init(id: "食べます")])
        ])
    }

    func japaneseCondition(_ form: String, dimensions: [UsageContext.Role], register: Bool = false) -> UsageCondition {
        let markings: [UsageCondition.Requirement] = dimensions.map {
            .init(.politeness($0), allowedValues: [$0 == .addressee ? "polite" : "honorific"])
        }
        let setting: [UsageCondition.Requirement] = register ? [.init(.register, allowedValues: ["service dialogue"])] : []
        return .init(languageID: "ja", entryID: japaneseEntryID(for: form), formID: form, requirements: markings + setting)
    }

    func japaneseEntryID(for form: String?) -> String {
        switch form {
        case "召し上がる", "召し上がります": "eat-honorific"
        default: "eat"
        }
    }

    func japaneseReading(formID: String?, senseID: String? = "eat") throws -> ClauseReading {
        let verb = PreparedGrammaticalReading.Word.withLexicalReference(
            id: "verb", reference: .init(entryID: japaneseEntryID(for: formID), formID: formID, senseID: senseID)
        )
        let prepared = try prepared(languageID: "ja", words: [.init(id: "eater-word"), verb])
        let subject = ClauseReading.Argument(id: "subject", relationID: "subject", realization: .overt(.word("eater-word")))
        return .init(grammarReading: prepared, clauses: [.init(id: "clause", predicateWordID: verb.id, arguments: [subject])],
                     events: [.init(id: "eating", clauseID: "clause", roles: [
                        .init(roleID: "agent", participantID: "eater", argumentID: subject.id)
                     ])], participants: [.init(id: "eater"), .init(id: "listener"), .init(id: "narrator")])
    }

    func prepared(languageID: String, words: [PreparedGrammaticalReading.Word]) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "phrase", forms: words.map(\.id), boundaries: words.dropFirst().map { _ in .word })
        return .init(id: "reading", languageID: languageID, phrase: phrase, words: words, morphemes: words.enumerated().map {
            .init(id: "use-\($0.element.id)", morphemeID: "unit", grammaticalWordID: $0.element.id,
                  spans: [.init(wordIndex: $0.offset, segments: 0..<1)])
        })
    }

    func structure(languageID: String, entries: [WordEntry], categories: [String: Set<String>] = [:]) throws -> ClauseStructure {
        let grammar = try Grammar(languageID: languageID, categories: categories, morphemes: [.init(id: "unit")])
        let words = try WordStructure(grammar: grammar, entries: entries)
        return try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: ["agent"])
    }
}
