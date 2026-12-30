import LingvaKit
import XCTest

final class ClauseReadingTests: XCTestCase {
    func testClausePhraseMustContainItsPredicateAndOvertArguments() throws {
        let structure = try japaneseStructure()
        let reading = try japaneseReading()
        let arrest = reading.clauses[0]
        let escape = reading.clauses[1]
        let excludedPredicate = ClauseReading.Clause(
            id: escape.id, predicateWordID: escape.predicateWordID, phraseID: "time-phrase", arguments: escape.arguments
        )
        assertInvalid(replacing(reading, clauses: [arrest, excludedPredicate]), in: structure, pathPrefix: ["clauses", "1"])

        let externalObject = ClauseReading.Argument(
            id: "arrest-object", relationID: "object", realization: .overt(.phrase("time-phrase"))
        )
        let excludedArgument = ClauseReading.Clause(
            id: arrest.id, predicateWordID: arrest.predicateWordID, phraseID: arrest.phraseID,
            arguments: [arrest.arguments[0], externalObject]
        )
        assertInvalid(replacing(reading, clauses: [excludedArgument, escape]), in: structure,
                      pathPrefix: ["clauses", "0", "arguments", "1"])
    }

    func testDeepPhraseChainsValidateAndCyclesReportAuthoredMembers() throws {
        let structure = try japaneseStructure()
        let reading = try japaneseReading()
        let escape = reading.clauses[1]
        let deepEscape = ClauseReading.Clause(
            id: escape.id, predicateWordID: escape.predicateWordID, phraseID: "deep-0",
            arguments: escape.arguments, argumentsComplete: escape.argumentsComplete
        )
        let scoped = replacing(reading, clauses: [reading.clauses[0], deepEscape])
        let phraseDepth = 8_192
        let chain = nestedPhrases(depth: phraseDepth, cycling: false)
        let cycle = nestedPhrases(depth: phraseDepth, cycling: true)

        try [false, true].forEach { leafFirst in
            let valid = scoped.phrases + (leafFirst ? Array(chain.reversed()) : chain)
            try structure.validate(replacing(scoped, phrases: valid))

            let invalid = scoped.phrases + (leafFirst ? Array(cycle.reversed()) : cycle)
            XCTAssertThrowsError(try structure.validate(replacing(scoped, phrases: invalid))) { error in
                guard let validation = error as? Grammar.ValidationError else {
                    return XCTFail("Expected a grammar validation error, received \(error)")
                }
                let path = validation.path
                guard path.count == 4, path[0] == "phrases", path[2] == "members",
                      let phraseIndex = Int(path[1]), (scoped.phrases.count..<invalid.count).contains(phraseIndex),
                      let memberIndex = Int(path[3]), invalid[phraseIndex].members.indices.contains(memberIndex)
                else {
                    return XCTFail("Expected an authored phrase member path, received \(path)")
                }
                switch invalid[phraseIndex].members[memberIndex] {
                case .phrase:
                    XCTAssertTrue(validation.reason.contains("cyclic"))
                case .word:
                    XCTFail("The cycle must be located at a phrase reference")
                }
            }
        }
    }

    func testEventRoleCannotReferToAnArgumentFromAnotherClause() throws {
        let structure = try japaneseStructure()
        let reading = try japaneseReading()
        let wrongEvent = ClauseReading.Event(id: "escape-event", clauseID: "escape-clause", roles: [
            .init(roleID: "agent", participantID: "man-participant", argumentID: "arrest-object")
        ])
        assertInvalid(replacing(reading, events: [reading.events[0], wrongEvent]), in: structure,
                      pathPrefix: ["events", "1", "roles", "0", "argumentID"])
    }

    func testJapaneseOvertObjectAndUnexpressedSubjectShareAParticipant() throws {
        let structure = try japaneseStructure()
        let reading = try japaneseReading()
        try structure.validate(reading)

        let arrestEvent = try XCTUnwrap(reading.events.first { $0.id == "arrest-event" })
        let escapeEvent = try XCTUnwrap(reading.events.first { $0.id == "escape-event" })
        XCTAssertEqual(arrestEvent.clauseID, "arrest-clause")
        XCTAssertEqual(escapeEvent.clauseID, "escape-clause")
        let arrestClause = try XCTUnwrap(reading.clauses.first { $0.id == arrestEvent.clauseID })
        let escapeClause = try XCTUnwrap(reading.clauses.first { $0.id == escapeEvent.clauseID })
        XCTAssertEqual(arrestClause.predicateWordID, "arrested")
        XCTAssertEqual(escapeClause.predicateWordID, "escaped")
        let arrestedMan = try XCTUnwrap(arrestClause.arguments.first { $0.id == "arrest-object" })
        let escapedMan = try XCTUnwrap(escapeClause.arguments.first { $0.id == "escape-subject" })
        let arrestSubject = try XCTUnwrap(arrestClause.arguments.first { $0.id == "arrest-subject" })
        XCTAssertEqual(arrestSubject.relationID, "subject")
        XCTAssertEqual(arrestSubject.realization, .overt(.phrase("police-phrase")))
        XCTAssertEqual(arrestSubject.features["case"], .specified("nominative"))
        XCTAssertNotEqual(arrestedMan.id, escapedMan.id)
        XCTAssertEqual(arrestedMan.relationID, "object")
        XCTAssertEqual(arrestedMan.realization, .overt(.phrase("man-phrase")))
        XCTAssertEqual(arrestedMan.features["case"], .specified("accusative"))
        XCTAssertEqual(escapedMan.relationID, "subject")
        XCTAssertEqual(escapedMan.realization, .unexpressed)
        XCTAssertEqual(escapedMan.features["case"], .specified("nominative"))

        let policeRole = try XCTUnwrap(arrestEvent.roles.first { $0.argumentID == arrestSubject.id })
        let arrestRole = try XCTUnwrap(arrestEvent.roles.first { $0.argumentID == arrestedMan.id })
        let escapeRole = try XCTUnwrap(escapeEvent.roles.first { $0.argumentID == escapedMan.id })
        XCTAssertEqual(policeRole.roleID, "agent")
        XCTAssertEqual(policeRole.participantID, "police-participant")
        XCTAssertEqual(arrestRole.roleID, "patient")
        XCTAssertEqual(escapeRole.roleID, "agent")
        XCTAssertEqual(arrestRole.participantID, "man-participant")
        XCTAssertEqual(escapeRole.participantID, arrestRole.participantID)
        XCTAssertEqual(reading.participants.map(\.id), ["police-participant", "man-participant"])

        let overtWords = ["police", "man", "arrested", "days-later", "escaped"]
        XCTAssertEqual(reading.wordOrder, overtWords)
        XCTAssertEqual(reading.grammarReading.words.map(\.id), Array(overtWords.reversed()))
        XCTAssertEqual(reading.grammarReading.phrase.forms, overtWords)
        XCTAssertEqual(reading.grammarReading.morphemes.count, overtWords.count)
        let arrestVP = try XCTUnwrap(reading.phrases.first { $0.id == "arrest-vp" })
        XCTAssertEqual(arrestVP.members, [.word("arrested"), .phrase("man-phrase")])
        XCTAssertEqual(arrestVP.headWordID, "arrested")
    }

    func testPhraseReferencesRejectCyclesAndUnknownMembers() throws {
        let structure = try japaneseStructure()
        let reading = try japaneseReading()
        let cyclic = reading.phrases + [
            .init(id: "loop-a", members: [.phrase("loop-b")]),
            .init(id: "loop-b", members: [.phrase("loop-a")])
        ]
        assertInvalid(replacing(reading, phrases: cyclic), in: structure, pathPrefix: ["phrases"])

        let unknown = reading.phrases + [.init(id: "bad-phrase", members: [.phrase("missing-phrase")])]
        assertInvalid(replacing(reading, phrases: unknown), in: structure,
                      pathPrefix: ["phrases", String(reading.phrases.count), "members", "0"])
    }

    func testSuppliedWordOrderContainsExactlyTheOvertWords() throws {
        let structure = try japaneseStructure()
        let reading = try japaneseReading()
        let order = try XCTUnwrap(reading.wordOrder)
        let firstFour = Array(order.dropLast())
        assertInvalid(replacing(reading, wordOrder: firstFour), in: structure, pathPrefix: ["wordOrder"])
        assertInvalid(replacing(reading, wordOrder: firstFour + ["police"]), in: structure, pathPrefix: ["wordOrder", "4"])
        assertInvalid(replacing(reading, wordOrder: firstFour + ["zero-pronoun"]), in: structure, pathPrefix: ["wordOrder", "4"])
        assertInvalid(replacing(reading, wordOrder: Array(order.reversed())), in: structure, pathPrefix: ["wordOrder", "1"])

        let unspecified = ClauseReading(grammarReading: reading.grammarReading, clauses: reading.clauses, phrases: reading.phrases,
                                        events: reading.events, participants: reading.participants)
        try structure.validate(unspecified)
        XCTAssertNil(unspecified.wordOrder)
    }

    func testUnknownGrammaticalRelationAndSemanticRoleAreLocatedSeparately() throws {
        let structure = try japaneseStructure()
        let reading = try japaneseReading()
        let escape = reading.clauses[1]
        let invalidSubject = ClauseReading.Argument(id: "escape-subject", relationID: "agent", realization: .unexpressed)
        let invalidClause = ClauseReading.Clause(id: escape.id, predicateWordID: escape.predicateWordID, phraseID: escape.phraseID,
                                                 arguments: [invalidSubject])
        assertInvalid(replacing(reading, clauses: [reading.clauses[0], invalidClause]), in: structure,
                      pathPrefix: ["clauses", "1", "arguments", "0", "relationID"])

        let invalidRole = ClauseReading.Role(roleID: "subject", participantID: "man-participant", argumentID: "escape-subject")
        let invalidEvent = ClauseReading.Event(id: "escape-event", clauseID: escape.id, roles: [invalidRole])
        assertInvalid(replacing(reading, events: [reading.events[0], invalidEvent]), in: structure,
                      pathPrefix: ["events", "1", "roles", "0", "roleID"])
    }
}

private extension ClauseReadingTests {
    func assertInvalid(
        _ reading: ClauseReading, in structure: ClauseStructure, pathPrefix: [String],
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try structure.validate(reading), file: file, line: line) { error in
            let path = (error as? Grammar.ValidationError)?.path
            XCTAssertEqual(path?.starts(with: pathPrefix), true, "Unexpected error path: \(String(describing: path))", file: file, line: line)
        }
    }

    func japaneseReading() throws -> ClauseReading {
        // Ouchi et al. (2017), Figure 1 and §2.1, https://aclanthology.org/P17-1146.pdf.
        // The labels and placeholder spans identify the overt groups. Phrase grouping and semantic labels are supplied here.
        let overtWords = ["police", "man", "arrested", "days-later", "escaped"]
        let phonologicalPhrase = try PhonologicalPhrase(id: "japanese-phrase", forms: overtWords, boundaries: Array(repeating: .word, count: 4))
        let grammarReading = PreparedGrammaticalReading(
            id: "japanese-reading", languageID: "ja", phrase: phonologicalPhrase,
            words: overtWords.reversed().map { .init(id: $0) },
            morphemes: overtWords.enumerated().map { index, id in
                .init(id: "\(id)-morpheme", morphemeID: id, grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
            }
        )
        return ClauseReading(grammarReading: grammarReading, clauses: [
            .init(id: "arrest-clause", predicateWordID: "arrested", phraseID: "arrest-phrase", arguments: [
                .init(id: "arrest-subject", relationID: "subject", realization: .overt(.phrase("police-phrase")),
                      features: ["case": .specified("nominative")]),
                .init(id: "arrest-object", relationID: "object", realization: .overt(.phrase("man-phrase")),
                      features: ["case": .specified("accusative")])
            ], argumentsComplete: true),
            .init(id: "escape-clause", predicateWordID: "escaped", phraseID: "escape-phrase", arguments: [
                .init(id: "escape-subject", relationID: "subject", realization: .unexpressed, features: ["case": .specified("nominative")])
            ], argumentsComplete: true)
        ], phrases: [
            .init(id: "arrest-phrase", members: [.phrase("arrest-vp"), .phrase("police-phrase")], headWordID: "arrested"),
            .init(id: "arrest-vp", members: [.word("arrested"), .phrase("man-phrase")], headWordID: "arrested"),
            .init(id: "police-phrase", members: [.word("police")], headWordID: "police"),
            .init(id: "man-phrase", members: [.word("man")], headWordID: "man"),
            .init(id: "escape-phrase", members: [.word("escaped"), .phrase("time-phrase")], headWordID: "escaped"),
            .init(id: "time-phrase", members: [.word("days-later")], headWordID: "days-later")
        ], events: [
            .init(id: "arrest-event", clauseID: "arrest-clause", roles: [
                .init(roleID: "agent", participantID: "police-participant", argumentID: "arrest-subject"),
                .init(roleID: "patient", participantID: "man-participant", argumentID: "arrest-object")
            ]),
            .init(id: "escape-event", clauseID: "escape-clause", roles: [
                .init(roleID: "agent", participantID: "man-participant", argumentID: "escape-subject")
            ])
        ], participants: [
            .init(id: "police-participant", label: "police"), .init(id: "man-participant", label: "man")
        ], wordOrder: overtWords)
    }

    func japaneseStructure() throws -> ClauseStructure {
        let grammar = try Grammar(languageID: "ja", categories: ["case": ["accusative", "nominative"]], morphemes: [
            .init(id: "police"), .init(id: "man"), .init(id: "arrested"), .init(id: "days-later"), .init(id: "escaped")
        ])
        let words = try WordStructure(grammar: grammar, entries: [])
        return try ClauseStructure(words: words, relationIDs: ["subject", "object"], roleIDs: ["agent", "patient"])
    }

    func nestedPhrases(depth: Int, cycling: Bool) -> [ClauseReading.Phrase] {
        (0..<depth).map { index in
            let members: [ClauseReading.Member]
            if index + 1 < depth {
                members = [.phrase("deep-\(index + 1)")]
            } else {
                members = cycling ? [.word("escaped"), .phrase("deep-0")] : [.word("escaped")]
            }
            return .init(id: "deep-\(index)", members: members, headWordID: "escaped")
        }
    }

    func replacing(
        _ reading: ClauseReading, clauses: [ClauseReading.Clause]? = nil, phrases: [ClauseReading.Phrase]? = nil,
        events: [ClauseReading.Event]? = nil, wordOrder: [String]? = nil
    ) -> ClauseReading {
        ClauseReading(grammarReading: reading.grammarReading, clauses: clauses ?? reading.clauses, phrases: phrases ?? reading.phrases,
                      events: events ?? reading.events, participants: reading.participants, wordOrder: wordOrder ?? reading.wordOrder)
    }
}
