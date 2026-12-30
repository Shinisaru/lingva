import LingvaKit
import XCTest

final class SharedUsageRestrictionTests: XCTestCase {
    func testCoverageMustValidateBeforeCheckingTheSelectedRestriction() throws {
        let fixture = try Fixture.german()
        let context = UsageContext(politeness: [.addressee: "polite"])
        let detailed = try fixture.reading(entry: "polite-address", form: "Sie")
        let whole = try fixture.reading(entry: "polite-address", form: "Sie", whole: true)
        let definitions = [fixture.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])])]
        let links = [fixture.link("polite", "polite-address", "Sie")]
        let check = try fixture.check("polite", definitions, links, in: detailed, context: context)
        XCTAssertEqual(try fixture.check("polite", definitions, links, in: whole, context: context), check)
        XCTAssertEqual(check.check.outcome, .fits)
        XCTAssertEqual(check.check.form?.id, "Sie")
        XCTAssertNil(check.check.form?.morphemes)
        XCTAssertEqual(try fixture.clauses.checkUsage(check.check.condition, for: "word", context: context, in: detailed.reading),
                       check.check)

        let foreign = Sample(claims: [
            .init(grammaticalWordID: "word", spokenPositions: [.init(readingID: "another-reading", wordIndex: 0)])
        ], reading: whole.reading)
        assertError(["wholeForms", "0", "spokenPositions", "0", "readingID"], "spoken position belongs to another reading") {
            try fixture.check("unknown", [], [], in: foreign, context: context)
        }
        let missingDetailed = try fixture.reading(entry: "polite-address", form: "Sie", whole: true, cueSegments: nil)
        XCTAssertThrowsError(try fixture.check("polite", definitions, links, in: missingDetailed, context: context)) {
            XCTAssertEqual($0 as? AnalyzedPhonologicalPhrase.ValidationError, .init(
                path: ["forms", "1", "segments", "0"], reason: "input segment has no morpheme owner"
            ))
        }
    }

    func testExactFormLinksUseTheEntryAndPreserveUnknownFormOrSense() throws {
        let fixture = try Fixture.japanese()
        let selected = try fixture.reading(entry: "eat", form: "食べます", sense: "eat")
        let homonymousForm = try fixture.reading(entry: "other", form: "食べます")
        let entryOnly = try fixture.reading(entry: "eat", form: nil)
        let definitions = [fixture.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])])]
        let exact = fixture.link("polite", "eat", "食べます")
        let general = fixture.link("polite", "eat")
        let context = UsageContext(politeness: [.addressee: "polite"])

        [homonymousForm, entryOnly].forEach { sample in
            assertError(["restrictionID"], "restriction is not linked to the occurrence's selection") {
                try fixture.check("polite", definitions, [exact], in: sample, context: context)
            }
        }
        let linked = try fixture.check("polite", definitions, [exact, general], in: selected, context: context)
        XCTAssertEqual(linked.links, [exact, general])
        XCTAssertEqual(linked.check.requirementChecks.count, 1)
        XCTAssertEqual(linked.check.sense?.id, "eat")
        let onlyEntry = try fixture.check("polite", definitions, [exact, general], in: entryOnly, context: context)
        XCTAssertEqual(onlyEntry.links, [general])
        XCTAssertNil(onlyEntry.check.form)
        XCTAssertNil(onlyEntry.check.sense)
        XCTAssertEqual(onlyEntry.check.outcome, .fits)
    }

    func testGermanCountRestrictionsStayIndependentOfPolitenessAndAgreement() throws {
        let fixture = try Fixture.german()
        let definitions = [
            fixture.restriction("familiar", [.init(.politeness(.addressee), allowedValues: ["familiar"])]),
            fixture.restriction("singular-address", [.init(.addresseeCount, allowedValues: ["one"])]),
            fixture.restriction("plural-address", [.init(.addresseeCount, allowedValues: ["several"])]),
            fixture.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])])
        ]
        let links = [
            fixture.link("familiar", "familiar-singular"), fixture.link("familiar", "familiar-plural"),
            fixture.link("singular-address", "familiar-singular", "du"), fixture.link("plural-address", "familiar-plural", "ihr"),
            fixture.link("polite", "polite-address", "Sie")
        ]
        let rows = [("familiar-singular", "du", "singular-address", "one", "several"),
                    ("familiar-plural", "ihr", "plural-address", "several", "one")]
        try rows.forEach { entry, form, countRestriction, fit, conflict in
            let sample = try fixture.reading(entry: entry, form: form, whole: true)
            let cases: [(String?, UsageCheck.Outcome)] = [(fit, .fits), (conflict, .conflicts), (nil, .insufficientInformation)]
            try cases.forEach { count, expected in
                let context = UsageContext(addresseeCount: count, politeness: [.addressee: "familiar"])
                XCTAssertEqual(try fixture.check("familiar", definitions, links, in: sample, context: context).check.outcome, .fits)
                let countResult = try fixture.check(countRestriction, definitions, links, in: sample, context: context)
                XCTAssertEqual(countResult.check.outcome, expected)
                XCTAssertEqual(countResult.check.requirementChecks.map(\.observedValue), [count])
            }
        }
        let sie = try fixture.reading(entry: "polite-address", form: "Sie", whole: true)
        XCTAssertEqual(sie.reading.grammarReading.words[1].features["number"]?.value, .specified("plural"))
        try (["one", "several", nil] as [String?]).forEach { count in
            let result = try fixture.check("polite", definitions, links, in: sie, context: .init(
                addresseeCount: count, politeness: [.addressee: "polite"]
            ))
            XCTAssertEqual(result.check.outcome, .fits)
            XCTAssertEqual(result.check.context.addresseeCount, count)
            XCTAssertEqual(result.check.requirementChecks.map(\.requirement.dimension), [.politeness(.addressee)])
        }
    }

    func testInvalidDeclarationsAndLinksNameTheirAuthoredFields() throws {
        let fixture = try Fixture.japanese()
        let active = fixture.restriction("active", [.init(.register, allowedValues: ["conversation"])])
        let repeated = fixture.restriction("duplicate-dimension", active.requirements + active.requirements)
        let blankValue = fixture.restriction("blank-value", [.init(.register, allowedValues: [""])])
        let link = fixture.link("active", "eat", "食べます")
        let rows: [([UsageRestriction], [Link], [String], String)] = [
            ([.init(id: "active", languageID: "de", requirements: [])], [], ["restrictions", "0", "languageID"],
             "usage restriction belongs to another variety"),
            ([fixture.restriction(" ", [])], [], ["restrictions", "0", "id"], "blank usage restriction ID"),
            ([active, active], [], ["restrictions", "1", "id"], "duplicate usage restriction ID"),
            ([repeated], [], ["restrictions", "0", "requirements", "1", "dimension"], "repeated usage dimension"),
            ([blankValue], [], ["restrictions", "0", "requirements", "0", "allowedValues"], "supply at least one nonempty value"),
            ([active], [.init(languageID: "de", restrictionID: "active", entryID: "eat", formID: "食べます")], ["links", "0", "languageID"],
             "usage restriction link belongs to another variety"),
            ([active], [fixture.link("missing", "eat")], ["links", "0", "restrictionID"], "unknown usage restriction"),
            ([active], [fixture.link("active", "missing")], ["links", "0", "entryID"], "unknown entry"),
            ([active], [fixture.link("active", "eat", "召し上がります")], ["links", "0", "formID"], "unknown form on the linked entry"),
            ([active], [link, link], ["links", "1"], "duplicate usage restriction link")
        ]
        rows.forEach { definitions, links, path, reason in
            assertError(path, reason) { try fixture.clauses.validateUsageRestrictions(definitions, links: links) }
        }
        try fixture.clauses.validateUsageRestrictions([active], links: [link, fixture.link("active", "other", "食べます")])
        let sample = try fixture.reading(entry: "eat", form: "食べます")
        assertError(["restrictionID"], "unknown usage restriction") {
            try fixture.check("missing", [active], [link], in: sample, context: .init())
        }
        assertError(["wordID"], "unknown word occurrence") {
            try fixture.clauses.checkUsageRestriction("active", restrictions: [active], links: [link], for: "foreign-word",
                                                      context: .init(), in: sample.reading)
        }
    }

    func testReusedInterpretationIdsKeepIndependentParticipantContext() throws {
        let fixture = try Fixture.japanese()
        let first = try fixture.reading(entry: "eat", form: "食べます", whole: true, participantLabel: "first listener")
        let second = try fixture.reading(entry: "eat", form: "食べます", whole: true, participantLabel: "second listener")
        XCTAssertEqual(first.reading.grammarReading, second.reading.grammarReading)
        XCTAssertEqual(first.claims, second.claims)
        let restriction = fixture.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])])
        let link = fixture.link("polite", "eat", "食べます")
        let rows: [(Sample, String, UsageContext, UsageCheck.Outcome)] = [
            (first, "first listener", .init(participants: [.addressee: "audience"], politeness: [.addressee: "polite"]), .fits),
            (second, "second listener", .init(participants: [.addressee: "audience"]), .insufficientInformation)
        ]
        try [rows, Array(rows.reversed())].forEach { order in
            try order.forEach { sample, label, context, expected in
                let result = try fixture.check("polite", [restriction], [link], in: sample, context: context)
                XCTAssertEqual(result.check.participants[.addressee]?.label, label)
                XCTAssertEqual(result.check.context, context)
                XCTAssertEqual(result.check.outcome, expected)
            }
        }
        assertError(["context", "participants", "addressee"], "unknown participant in this reading") {
            try fixture.check("polite", [restriction], [link], in: second, context: .init(participants: [.addressee: "foreign"]))
        }
    }

    func testRevisingOneDefinitionUpdatesAllItsLinksOnly() throws {
        let fixture = try Fixture.german()
        let forms = [("familiar-singular", "du"), ("familiar-plural", "ihr")]
        let links = forms.map { fixture.link("familiar", $0.0, $0.1) } + [fixture.link("polite", "polite-address")]
        let original = fixture.restriction("familiar", [.init(.politeness(.addressee), allowedValues: ["familiar"])])
        let revised = fixture.restriction("familiar", [.init(.politeness(.addressee), allowedValues: ["informal"])])
        let separate = fixture.restriction("polite", [.init(.politeness(.addressee), allowedValues: ["polite"])])
        let context = UsageContext(politeness: [.addressee: "familiar"])
        try forms.forEach { entry, form in
            let sample = try fixture.reading(entry: entry, form: form)
            let before = try fixture.check("familiar", [original, separate], links, in: sample, context: context)
            let after = try fixture.check("familiar", [revised, separate], links, in: sample, context: context)
            XCTAssertEqual(before.check.outcome, .fits)
            XCTAssertEqual(after.check.outcome, .conflicts)
            XCTAssertEqual(after.restriction, revised)
            XCTAssertEqual(after.links, before.links)
            XCTAssertEqual(after.check.context, before.check.context)
        }
        let sie = try fixture.reading(entry: "polite-address", form: "Sie")
        let polite = UsageContext(politeness: [.addressee: "polite"])
        XCTAssertEqual(try fixture.check("polite", [original, separate], links, in: sie, context: polite),
                       try fixture.check("polite", [revised, separate], links, in: sie, context: polite))
        assertError(["restrictionID"], "restriction is not linked to the occurrence's selection") {
            try fixture.check("familiar", [revised, separate], links, in: sie, context: polite)
        }
    }

    func testSameParticipantKeepsListenerAndReferentEvidenceSeparate() throws {
        let fixture = try Fixture.japanese()
        let polite = fixture.restriction("listener", [.init(.politeness(.addressee), allowedValues: ["polite"])])
        let honorific = fixture.restriction("referent", [.init(.politeness(.referent), allowedValues: ["honorific"])])
        let contextSpecific = fixture.restriction("dialogue", polite.requirements + honorific.requirements + [
            .init(.register, allowedValues: ["service dialogue"])
        ])
        let unmarked = fixture.restriction("no-requirements", [])
        let definitions = [polite, honorific, contextSpecific, unmarked]
        let links = [
            fixture.link("listener", "eat", "食べます"), fixture.link("listener", "honorific-eat", "召し上がります"),
            fixture.link("referent", "honorific-eat"), fixture.link("dialogue", "honorific-eat", "召し上がります"),
            fixture.link("no-requirements", "eat", "食べる")
        ]
        let sample = try fixture.reading(entry: "honorific-eat", form: "召し上がります", sense: "eat", whole: true)
        let context = UsageContext(register: "conversation", participants: [.addressee: "audience", .referent: "audience"],
                                   politeness: [.addressee: "polite"])
        let listener = try fixture.check("listener", definitions, links, in: sample, context: context)
        let referent = try fixture.check("referent", definitions, links, in: sample, context: context)
        let both = try fixture.check("dialogue", definitions, links, in: sample, context: context)
        XCTAssertEqual(listener.check.outcome, .fits)
        XCTAssertEqual(referent.check.outcome, .insufficientInformation)
        XCTAssertEqual(both.check.outcome, .conflicts)
        XCTAssertEqual(both.check.requirementChecks.map(\.outcome), [.fits, .insufficientInformation, .conflicts])
        XCTAssertEqual(both.check.participants.mapValues(\.id), [.addressee: "audience", .referent: "audience"])

        let alternate = UsageContext(politeness: [.addressee: "polite", .referent: "honorific"])
        let otherForm = try fixture.reading(entry: "eat", form: "食べます", sense: "eat")
        XCTAssertEqual(try fixture.check("listener", definitions, links, in: otherForm, context: alternate).check.outcome, .fits)
        XCTAssertEqual(try fixture.check("referent", definitions, links, in: sample, context: alternate).check.outcome, .fits)
        let plain = try fixture.reading(entry: "eat", form: "食べる", sense: "eat")
        let unconstrained = try fixture.check("no-requirements", definitions, links, in: plain, context: .init())
        XCTAssertEqual(unconstrained.check.outcome, .unconstrained)
        XCTAssertTrue(unconstrained.check.requirementChecks.isEmpty)
    }
}

private typealias Claim = WordStructure.WholeFormCoverage
private typealias Link = UsageRestriction.Link
private typealias Reading = PreparedGrammaticalReading

private struct Sample {
    let claims: [Claim]?
    let reading: ClauseReading
}

private struct Fixture {
    let clauses: ClauseStructure
    let language: Language

    init(id: String, formsByEntry: [(String, [String])], verbalNumber: Bool = false) throws {
        let spellingIDs = Set(formsByEntry.flatMap { $0.1 }).union(["cue"])
        let forms = try spellingIDs.map { try PhonologicalForm(id: $0, syllables: [.init(nucleus: ["placeholder"], stress: .unannotated)]) }
        let phonology = try Phonology(phonemes: ["placeholder": PhonemeFixture.vowel(id: "placeholder")])
        language = try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                                phonology: phonology)
        let grammar = try Grammar(languageID: id, categories: verbalNumber ? ["number": ["plural"]] : [:], morphemes: [.init(id: "token")])
        let entries = formsByEntry.map { entryID, forms in
            WordEntry(id: entryID, senses: id == "ja" ? [.init(id: "eat", gloss: "eat")] : [],
                      forms: forms.map { .init(id: $0, phonologicalFormIDs: [$0]) })
        }
        let words = try WordStructure(grammar: grammar, entries: entries)
        clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
    }
}

private extension Fixture {
    static func german() throws -> Self {
        try .init(id: "de", formsByEntry: [("familiar-singular", ["du"]), ("familiar-plural", ["ihr"]), ("polite-address", ["Sie"])],
                  verbalNumber: true)
    }

    static func japanese() throws -> Self {
        try .init(id: "ja", formsByEntry: [
            ("eat", ["食べる", "食べます"]), ("honorific-eat", ["召し上がる", "召し上がります"]), ("other", ["食べます"])
        ])
    }

    func check(
        _ id: String, _ definitions: [UsageRestriction], _ links: [Link], in sample: Sample, context: UsageContext
    ) throws -> UsageRestrictionCheck {
        if let claims = sample.claims {
            return try clauses.checkUsageRestrictionWithCoverage(
                id, restrictions: definitions, links: links, for: "word", context: context,
                in: sample.reading, language: language, wholeForms: claims
            )
        }
        return try clauses.checkUsageRestriction(id, restrictions: definitions, links: links, for: "word", context: context, in: sample.reading)
    }

    func link(_ restrictionID: String, _ entryID: String, _ formID: String? = nil) -> Link {
        .init(languageID: language.id, restrictionID: restrictionID, entryID: entryID, formID: formID)
    }

    func reading(
        entry: String, form: String?, sense: String? = nil, whole: Bool = false, participantLabel: String? = nil,
        cueSegments: Range<Int>? = 0..<1
    ) throws -> Sample {
        let phrase = try PhonologicalPhrase(id: "spoken", forms: [form ?? "cue", "cue"], boundaries: [.word])
        let word = Reading.Word.withLexicalReference(id: "word", reference: .init(entryID: entry, formID: form, senseID: sense))
        let cue = form == "Sie"
            ? Reading.Word.withFeatures(id: "cue", features: ["number": .init(value: .specified("plural"))]) : .init(id: "cue")
        var spans = whole ? [] : [Reading.MorphemeOccurrence(id: "word-use", morphemeID: "token", grammaticalWordID: "word",
                                                             spans: [.init(wordIndex: 0, segments: 0..<1)])]
        if let cueSegments {
            spans.append(.init(id: "cue-use", morphemeID: "token", grammaticalWordID: "cue", spans: [.init(wordIndex: 1, segments: cueSegments)]))
        }
        let prepared = Reading(id: "use", languageID: language.id, phrase: phrase, words: [word, cue], morphemes: spans)
        let reading = ClauseReading(grammarReading: prepared, clauses: [.init(id: "main", predicateWordID: cue.id)],
                                    participants: [.init(id: "audience", label: participantLabel)], wordOrder: ["word", "cue"])
        return .init(claims: whole ? [.init(grammaticalWordID: "word", spokenPositions: [.init(readingID: prepared.id, wordIndex: 0)])] : nil,
                     reading: reading)
    }

    func restriction(_ id: String, _ requirements: [UsageCondition.Requirement]) -> UsageRestriction {
        .init(id: id, languageID: language.id, requirements: requirements)
    }
}

private func assertError<T>(
    _ path: [String], _ reason: String, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> T
) {
    XCTAssertThrowsError(try operation(), file: file, line: line) {
        XCTAssertEqual($0 as? Grammar.ValidationError, .init(path: path, reason: reason), file: file, line: line)
    }
}
