import Foundation
import LingvaKit
import XCTest

final class SavedUsageTests: XCTestCase {
    func testGermanPoliteAddressRetainsUnknownAddresseeCountInBothCoverageModes() throws {
        let fixture = try SavedUsageFixture.german()
        let restrictions = [
            fixture.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])]),
            fixture.restriction("unconstrained", []),
            fixture.restriction("unused", [.init(.register, allowedValues: ["formal"])])
        ]
        let links = [
            fixture.link("polite", "formal", "Sie"), fixture.link("unconstrained", "formal"), fixture.link("polite", "formal")
        ]
        let polite = UsageContext(politeness: [.addressee: "polite"])
        let selections = [selection("polite", context: polite), selection("unconstrained")]
        let samples = try [false, true].map { mixed in
            try fixture.reading(entry: "formal", form: "Sie", mixed: mixed).selecting(selections)
        }
        let entry = try fixture.entry(restrictions, links: links, samples: samples)
        try withReopened([entry]) { entries in
            let saved = try XCTUnwrap(entries.first)
            let description = try XCTUnwrap(saved.description)
            XCTAssertEqual(description.clauses?.usageRestrictions, restrictions)
            XCTAssertEqual(description.clauses?.usageRestrictionLinks, links)
            XCTAssertEqual(description.clauseReadings.map(\.usageSelections), [selections, selections])
            try description.clauseReadings.forEach { reading in
                let checks = try assertAdHocParity(in: saved, reading: reading)
                XCTAssertEqual(checks.map(\.check.outcome), [.fits, .unconstrained])
                XCTAssertEqual(checks.map(\.links), [[links[0], links[2]], [links[1]]])
                let politeCheck = try XCTUnwrap(checks.first).check
                XCTAssertEqual(politeCheck.requirementChecks.map(\.observedValue), ["polite"])
                XCTAssertNil(politeCheck.context.addresseeCount)
                XCTAssertEqual(checks.last?.check.requirementChecks, [])
                XCTAssertEqual(reading.grammarReading.words.last?.features["number"]?.value, .specified("plural"))
            }
        }
    }

    func testJapaneseCuesStayIndependentAcrossReorderedInterpretationsAndVarieties() throws {
        let japanese = try SavedUsageFixture.japanese()
        let german = try SavedUsageFixture.german()
        let japaneseRules = [
            japanese.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])]),
            japanese.restriction("referent", [.init(.politeness(.referent), allowedValues: ["honorific"])])
        ]
        let japaneseLinks = [
            japanese.link("polite", "eat-honorific", "召し上がります"), japanese.link("referent", "eat-honorific")
        ]
        let germanRules = [german.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["formal"])])]
        let germanLinks = [german.link("polite", "formal")]
        let participantIDs: [UsageContext.Role: String] = [.addressee: "person", .referent: "person"]
        let contexts: [UsageContext] = [
            .init(participants: participantIDs, politeness: [.addressee: "polite"]),
            .init(participants: participantIDs, politeness: [.addressee: "polite", .referent: "honorific"]),
            .init(participants: participantIDs, politeness: [.addressee: "casual", .referent: "honorific"])
        ]
        let authored = [
            [selection("referent", context: contexts[0]), selection("polite", context: contexts[0])],
            [selection("polite", context: contexts[1]), selection("referent", context: contexts[1])],
            [selection("polite", context: contexts[2]), selection("referent", context: contexts[2])],
            []
        ]
        let outcomes: [[UsageCheck.Outcome]] = [
            [.insufficientInformation, .fits], [.fits, .fits], [.conflicts, .fits], []
        ]
        let germanSample = try german.reading(entry: "formal", form: "Sie", readingID: "shared", mixed: true)
            .selecting([selection("polite", context: contexts[0])])
        let germanEntry = try german.entry(germanRules, links: germanLinks, samples: [germanSample])
        try [Array(authored.indices), Array(authored.indices.reversed())].forEach { order in
            let samples = try order.map { index in
                try japanese.reading(entry: "eat-honorific", form: "召し上がります", sense: "eat", readingID: "shared",
                                     mixed: true, participantLabel: "person-\(index)").selecting(authored[index])
            }
            let japaneseEntry = try japanese.entry(japaneseRules, links: japaneseLinks, samples: samples)
            try withReopened([germanEntry, japaneseEntry]) { entries in
                XCTAssertEqual(entries.map(\.language.id), [german.language.id, japanese.language.id])
                let germanReload = try XCTUnwrap(entries.first)
                let japaneseReload = try XCTUnwrap(entries.last)
                let other = try XCTUnwrap(germanReload.description?.clauseReadings.first)
                XCTAssertEqual(try assertAdHocParity(in: germanReload, reading: other).map(\.check.outcome), [.conflicts])
                let description = try XCTUnwrap(japaneseReload.description)
                XCTAssertEqual(description.readings.map(\.id), ["shared"])
                XCTAssertEqual(description.clauseReadings.map(\.usageSelections), order.map { authored[$0] })
                try zip(order, description.clauseReadings).forEach { index, reading in
                    let checks = try assertAdHocParity(in: japaneseReload, reading: reading)
                    XCTAssertEqual(checks.map(\.check.outcome), outcomes[index])
                    XCTAssertEqual(checks.map(\.restriction.languageID), Array(repeating: japanese.language.id, count: checks.count))
                    checks.forEach { result in
                        XCTAssertEqual(result.check.participants[.addressee]?.label, "person-\(index)")
                        XCTAssertEqual(result.check.participants[.addressee], result.check.participants[.referent])
                        XCTAssertEqual(result.check.sense?.id, "eat")
                    }
                }
            }
        }
    }

    func testRevisingOneSharedRuleChangesBothLinkedExamples() throws {
        let fixture = try SavedUsageFixture.german()
        let shared = fixture.restriction("familiar", [.init(.politeness(.addressee), allowedValues: ["familiar"])])
        let revised = fixture.restriction(shared.id, [.init(.politeness(.addressee), allowedValues: ["informal"])])
        let polite = fixture.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])])
        let links = [fixture.link(shared.id, "singular"), fixture.link(shared.id, "plural", "ihr"), fixture.link(polite.id, "formal")]
        let du = try fixture.reading(entry: "singular", form: "du").selecting([
            selection(shared.id, context: .init(register: "conversation", addresseeCount: "one", politeness: [.addressee: "familiar"]))
        ])
        let ihr = try fixture.reading(entry: "plural", form: "ihr", mixed: true).selecting([
            selection(shared.id, context: .init(addresseeCount: "several", politeness: [.addressee: "familiar"]))
        ])
        let sie = try fixture.reading(entry: "formal", form: "Sie").selecting([
            selection(polite.id, context: .init(politeness: [.addressee: "polite"]))
        ])
        let original = try fixture.entry([shared, polite], links: links, samples: [du, ihr, sie])
        try withReopened([original]) { entries in
            let loaded = try XCTUnwrap(entries.first)
            let saved = try XCTUnwrap(loaded.description)
            let clauses = try XCTUnwrap(saved.clauses).withUsageRestrictions([revised, polite], links: links)
            let edited = try LanguageDescription.withWholeFormCoverage(
                language: loaded.language, clauses: clauses, readings: saved.readings, clauseReadings: saved.clauseReadings,
                wholeFormsByReadingID: saved.wholeFormsByReadingID
            )
            let editedEntry = try LanguageConfiguration.Entry(language: loaded.language, description: edited)
            try withReopened([editedEntry]) { revisedEntries in
                let revisedEntry = try XCTUnwrap(revisedEntries.first)
                let updated = try XCTUnwrap(revisedEntry.description)
                XCTAssertEqual(updated.clauseReadings, saved.clauseReadings)
                XCTAssertEqual(updated.wholeFormsByReadingID, saved.wholeFormsByReadingID)
                let before = try saved.clauseReadings.flatMap { try assertAdHocParity(in: loaded, reading: $0) }
                let after = try updated.clauseReadings.flatMap { try assertAdHocParity(in: revisedEntry, reading: $0) }
                XCTAssertEqual(before.map(\.check.outcome), [.fits, .fits, .fits])
                XCTAssertEqual(after.map(\.check.outcome), [.conflicts, .conflicts, .fits])
                XCTAssertEqual(after.map(\.links), before.map(\.links))
                XCTAssertEqual(after.map(\.check.context.addresseeCount), ["one", "several", nil])
                XCTAssertEqual(after.first?.check.context.register, "conversation")
                XCTAssertEqual(after.last, before.last)
            }
        }
    }

    func testRevisingStoredLinkOrderAndScopePreservesOriginalChecks() throws {
        let fixture = try SavedUsageFixture.german()
        let polite = fixture.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])])
        let changed = fixture.restriction(polite.id, [.init(.politeness(.addressee), allowedValues: ["familiar"])])
        let free = fixture.restriction("unconstrained", [])
        let exact = fixture.link(polite.id, "formal", "Sie")
        let wide = fixture.link(polite.id, "formal")
        let unchanged = fixture.link(free.id, "formal")
        let context = UsageContext(participants: [.addressee: "person"], politeness: [.addressee: "polite"])
        let detailed = try fixture.reading(entry: "formal", form: "Sie").selecting([
            selection(polite.id, context: context), selection(free.id)
        ])
        let mixed = try fixture.reading(entry: "formal", form: "Sie", mixed: true).selecting([
            selection(polite.id, context: .init(participants: [.addressee: "person"])), selection(free.id)
        ])
        let original = try fixture.entry([polite, free], links: [exact, unchanged, wide], samples: [detailed, mixed])
        let description = try XCTUnwrap(original.description)
        let clauses = try XCTUnwrap(description.clauses)
        XCTAssertEqual(try clauses.withExpressionDeclarations([]), clauses)

        let originalChecks = try description.clauseReadings.flatMap { try assertAdHocParity(in: original, reading: $0) }
        XCTAssertEqual(originalChecks.map(\.check.outcome), [.fits, .unconstrained, .insufficientInformation, .unconstrained])
        XCTAssertEqual(originalChecks.map(\.links), [[exact, wide], [unchanged], [exact, wide], [unchanged]])

        let callerOnly = try clauses.checkUsageRestriction(
            polite.id, restrictions: [changed], links: [exact], for: "word", context: context, in: detailed.reading
        )
        XCTAssertEqual(callerOnly.check.outcome, .conflicts)
        XCTAssertEqual(callerOnly.links, [exact])
        XCTAssertThrowsError(try clauses.checkUsageRestriction(
            polite.id, restrictions: [changed], links: [exact, exact], for: "word", context: context, in: detailed.reading
        )) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["links", "1"])
        }

        try [[wide, unchanged, exact], [wide, unchanged]].forEach { links in
            let revisedClauses = try clauses.withUsageRestrictions([changed, free], links: links)
            XCTAssertNotEqual(revisedClauses, clauses)
            let revisedDescription = try LanguageDescription.withWholeFormCoverage(
                language: fixture.language, clauses: revisedClauses, readings: description.readings, clauseReadings: description.clauseReadings,
                wholeFormsByReadingID: description.wholeFormsByReadingID
            )
            let edited = try LanguageConfiguration.Entry(language: fixture.language, description: revisedDescription)
            let expectedLinks = links.filter { $0.restrictionID == polite.id }
            let checks = try revisedDescription.clauseReadings.flatMap { try assertAdHocParity(in: edited, reading: $0) }
            XCTAssertEqual(checks.map(\.check.outcome), [.conflicts, .unconstrained, .insufficientInformation, .unconstrained])
            XCTAssertEqual(checks.map(\.links), [expectedLinks, [unchanged], expectedLinks, [unchanged]])
            XCTAssertEqual(checks.map(\.check.word), originalChecks.map(\.check.word))
            XCTAssertEqual(checks.map(\.check.participants), originalChecks.map(\.check.participants))
            XCTAssertEqual(checks[1], originalChecks[1])
            XCTAssertEqual(checks[3], originalChecks[3])
            try withReopened([edited]) { entries in
                let reopened = try XCTUnwrap(entries.first)
                let readings = try XCTUnwrap(reopened.description).clauseReadings
                XCTAssertEqual(try readings.flatMap { try assertAdHocParity(in: reopened, reading: $0) }, checks)
            }
            XCTAssertEqual(try description.clauseReadings.flatMap { try assertAdHocParity(in: original, reading: $0) }, originalChecks)
        }
        try withReopened([original]) { entries in
            let reopened = try XCTUnwrap(entries.first)
            let readings = try XCTUnwrap(reopened.description).clauseReadings
            XCTAssertEqual(try readings.flatMap { try assertAdHocParity(in: reopened, reading: $0) }, originalChecks)
        }
    }

    func testSelectionsValidateTheirWordFormAndInterpretationLocalParticipants() throws {
        let fixture = try SavedUsageFixture.japanese()
        let rule = fixture.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])])
        let sample = try fixture.reading(entry: "eat-honorific", form: "召し上がります", mixed: true)
        let neighbor = try fixture.reading(entry: "eat-honorific", form: "召し上がります", mixed: true, participantID: "neighbor")
        let exact = fixture.link(rule.id, "eat-honorific", "召し上がります")
        XCTAssertEqual(sample.reading.grammarReading, neighbor.reading.grammarReading)
        typealias BadSelection = (links: [UsageRestriction.Link], selections: [UsageRestriction.Selection], path: [String])
        let cases: [BadSelection] = [
            ([exact], [selection("missing")], ["0", "restrictionID"]),
            ([exact], [selection(rule.id, wordID: "missing")], ["0", "wordID"]),
            ([exact], [selection(rule.id, wordID: "cue")], ["0", "wordID"]),
            ([fixture.link(rule.id, "other", "召し上がります")], [selection(rule.id)], ["0", "restrictionID"]),
            ([fixture.link(rule.id, "eat-honorific", "召し上がる")], [selection(rule.id)], ["0", "restrictionID"]),
            ([exact], [selection(rule.id, context: .init(participants: [.referent: "neighbor"]))],
             ["0", "context", "participants", "referent"]),
            ([exact], [selection(rule.id), selection(rule.id, context: .init(politeness: [.addressee: "polite"]))],
             ["1", "restrictionID"])
        ]
        cases.forEach { row in
            assertInvalid(owner: fixture.language.id, path: ["description", "clauseReadings", "1", "usageSelections"] + row.path) {
                try fixture.entry([rule], links: row.links, samples: [neighbor, sample.selecting(row.selections)])
            }
        }
    }

    func testUnusedDefinitionsAndLinksValidateAtTheirAuthoredFields() throws {
        let fixture = try SavedUsageFixture.japanese()
        let rule = fixture.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])])
        let link = fixture.link(rule.id, "eat-honorific", "召し上がります")
        let wrongOwnerRule = UsageRestriction(id: rule.id, languageID: "de-saved-usage", requirements: rule.requirements)
        let wrongOwnerLink = UsageRestriction.Link(languageID: "de-saved-usage", restrictionID: rule.id, entryID: "eat-honorific")
        let repeatedDimension = fixture.restriction("repeated", rule.requirements + rule.requirements)
        typealias InvalidDeclaration = (rules: [UsageRestriction], links: [UsageRestriction.Link], path: [String])
        let cases: [InvalidDeclaration] = [
            ([rule, wrongOwnerRule], [], ["usageRestrictions", "1", "languageID"]),
            ([rule, rule], [], ["usageRestrictions", "1", "id"]),
            ([rule, repeatedDimension], [], ["usageRestrictions", "1", "requirements", "1", "dimension"]),
            ([rule], [link, wrongOwnerLink], ["usageRestrictionLinks", "1", "languageID"]),
            ([rule], [link, fixture.link("missing", "eat-honorific")], ["usageRestrictionLinks", "1", "restrictionID"]),
            ([rule], [link, fixture.link(rule.id, "missing")], ["usageRestrictionLinks", "1", "entryID"]),
            ([rule], [link, fixture.link(rule.id, "other", "召し上がる")], ["usageRestrictionLinks", "1", "formID"]),
            ([rule], [link, link], ["usageRestrictionLinks", "1"])
        ]
        try cases.forEach { row in
            XCTAssertThrowsError(try fixture.entry(row.rules, links: row.links, samples: [])) {
                XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, row.path)
            }
        }
        try withReopened([fixture.entry([rule], links: [link], samples: [])]) { entries in
            let saved = try XCTUnwrap(entries.first?.description)
            XCTAssertTrue(saved.clauseReadings.isEmpty)
            XCTAssertEqual(saved.clauses?.usageRestrictions, [rule])
            XCTAssertEqual(saved.clauses?.usageRestrictionLinks, [link])
        }
    }
}

private extension SavedUsageTests {
    @discardableResult
    func assertAdHocParity(in entry: LanguageConfiguration.Entry, reading: ClauseReading) throws -> [UsageRestrictionCheck] {
        let description = try XCTUnwrap(entry.description)
        let clauses = try XCTUnwrap(description.clauses)
        let saved = try description.checkSavedUsage(in: reading, language: entry.language)
        let adHoc = try reading.usageSelections.map { selection in
            if let coverage = description.wholeFormsByReadingID[reading.grammarReading.id] {
                return try clauses.checkUsageRestrictionWithCoverage(
                    selection.restrictionID, restrictions: clauses.usageRestrictions, links: clauses.usageRestrictionLinks,
                    for: selection.wordID, context: selection.context, in: reading, language: entry.language, wholeForms: coverage
                )
            }
            return try clauses.checkUsageRestriction(
                selection.restrictionID, restrictions: clauses.usageRestrictions, links: clauses.usageRestrictionLinks,
                for: selection.wordID, context: selection.context, in: reading
            )
        }
        XCTAssertEqual(saved, adHoc)
        return saved
    }

    func assertInvalid<T>(
        owner: String, path: [String], file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> T
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) { error in
            guard let configurationError = error as? LanguageConfigurationError else {
                return XCTFail("Expected a configuration error, got \(error)", file: file, line: line)
            }
            switch configurationError {
            case let .invalidField(languageID, actualPath, _):
                XCTAssertEqual(languageID, owner, file: file, line: line)
                XCTAssertEqual(actualPath, path, file: file, line: line)
            default:
                XCTFail("Expected an indexed invalid field, got \(error)", file: file, line: line)
            }
        }
    }

    func selection(_ id: String, context: UsageContext = .init(), wordID: String = "word") -> UsageRestriction.Selection {
        .init(restrictionID: id, wordID: wordID, context: context)
    }

    func withReopened(_ entries: [LanguageConfiguration.Entry], _ check: ([LanguageConfiguration.Entry]) throws -> Void) throws {
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("usage.json")
            let bytes = try Schema26TestDocument.save(entries, at: url, version: 32)
            let reopened = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(reopened.entries, entries)
            XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: url, version: 32), bytes)
            try check(reopened.entries)
        }
    }
}

private struct SavedUsageFixture {
    struct Sample {
        let coverage: [WordStructure.WholeFormCoverage]
        let reading: ClauseReading

        init(coverage: [WordStructure.WholeFormCoverage], reading: ClauseReading) {
            self.coverage = coverage
            self.reading = reading
        }
    }

    let clauses: ClauseStructure
    let language: Language

    init(id: String, entries: [WordEntry]) throws {
        // Opaque segments keep the fixtures focused on usage rather than phonological description.
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let placeholder = Phoneme(id: "token", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                                  quantity: .unmarked)
        let phonology = try Phonology(phonemes: [placeholder.id: placeholder])
        let formIDs = Set(entries.flatMap(\.forms).flatMap { $0.phonologicalFormIDs ?? [] }).union(["cue"])
        let forms = try formIDs.map { try PhonologicalForm(id: $0, syllables: [.init(nucleus: [placeholder.id], stress: .unannotated)]) }
        language = try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                                phonology: phonology)
        let grammar = try Grammar(languageID: id, categories: ["number": ["plural"]], morphemes: [.init(id: "token")])
        let words = try WordStructure(grammar: grammar, entries: entries)
        clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
    }
}

private extension SavedUsageFixture {
    static func german() throws -> Self {
        try Self(id: "de-saved-usage", entries: [
            .init(id: "formal", senses: [], forms: [.init(id: "Sie", phonologicalFormIDs: ["Sie"])]),
            .init(id: "singular", senses: [], forms: [.init(id: "du", phonologicalFormIDs: ["du"])]),
            .init(id: "plural", senses: [], forms: [.init(id: "ihr", phonologicalFormIDs: ["ihr"])])
        ])
    }

    static func japanese() throws -> Self {
        try Self(id: "ja-saved-usage", entries: [
            .init(id: "eat-honorific", senses: [.init(id: "eat", gloss: "eat")], forms: [
                .init(id: "召し上がる", phonologicalFormIDs: ["召し上がる"]),
                .init(id: "召し上がります", phonologicalFormIDs: ["召し上がります"])
            ]),
            // A second entry with the same form ID is a deliberate ownership control.
            .init(id: "other", senses: [], forms: [.init(id: "召し上がります", phonologicalFormIDs: ["召し上がります"])])
        ])
    }

    func entry(
        _ restrictions: [UsageRestriction], links: [UsageRestriction.Link], samples: [Sample]
    ) throws -> LanguageConfiguration.Entry {
        var seen: Set<String> = []
        let prepared = samples.filter { seen.insert($0.reading.grammarReading.id).inserted }
        let coverage = Dictionary(uniqueKeysWithValues: prepared.map { ($0.reading.grammarReading.id, $0.coverage) })
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses.withUsageRestrictions(restrictions, links: links),
            readings: prepared.map(\.reading.grammarReading), clauseReadings: samples.map(\.reading), wholeFormsByReadingID: coverage
        )
        return try .init(language: language, description: description)
    }

    func link(_ restriction: String, _ entry: String, _ form: String? = nil) -> UsageRestriction.Link {
        .init(languageID: language.id, restrictionID: restriction, entryID: entry, formID: form)
    }

    func reading(
        entry: String, form: String, sense: String? = nil, readingID: String? = nil, mixed: Bool = false,
        participantID: String = "person", participantLabel: String? = nil
    ) throws -> Sample {
        let id = readingID ?? "\(form)-\(mixed ? "mixed" : "detailed")"
        let phrase = try PhonologicalPhrase(id: "phrase", forms: [form, "cue"], boundaries: [.word])
        typealias Reading = PreparedGrammaticalReading
        let word = Reading.Word.withLexicalReference(id: "word", reference: .init(entryID: entry, formID: form, senseID: sense))
        let cue = form == "Sie"
            ? Reading.Word.withFeatures(id: "cue", features: ["number": .init(value: .specified("plural"))]) : .init(id: "cue")
        let cueMaterial = Reading.MorphemeOccurrence(id: "cue-use", morphemeID: "token", grammaticalWordID: cue.id,
                                                    spans: [.init(wordIndex: 1, segments: 0..<1)])
        let wordMaterial = Reading.MorphemeOccurrence(id: "word-use", morphemeID: "token", grammaticalWordID: word.id,
                                                     spans: [.init(wordIndex: 0, segments: 0..<1)])
        let prepared = Reading(id: id, languageID: language.id, phrase: phrase, words: [word, cue],
                               morphemes: mixed ? [cueMaterial] : [wordMaterial, cueMaterial])
        let clause = ClauseReading(grammarReading: prepared, clauses: [.init(id: "main", predicateWordID: cue.id)],
                                   participants: [.init(id: participantID, label: participantLabel)], wordOrder: [word.id, cue.id])
        let coverage: [WordStructure.WholeFormCoverage] = mixed ? [
            .init(grammaticalWordID: word.id, spokenPositions: [.init(readingID: id, wordIndex: 0)])
        ] : []
        return .init(coverage: coverage, reading: clause)
    }

    func restriction(_ id: String, _ requirements: [UsageCondition.Requirement]) -> UsageRestriction {
        .init(id: id, languageID: language.id, requirements: requirements)
    }
}

private extension SavedUsageFixture.Sample {
    func selecting(_ selections: [UsageRestriction.Selection]) -> Self {
        .init(coverage: coverage, reading: reading.withUsageSelections(selections))
    }
}
