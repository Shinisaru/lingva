import Foundation
import LingvaKit
import XCTest

final class IntegratedSavedUsageTests: XCTestCase {
    func testRejectedUsageEditAndReopenedFamilySplitsPreserveValidFiles() throws {
        let main = try makeEntry(id: "question", allowed: "conversation", cues: ["conversation", "ceremony", nil])
        let neighbor = try makeEntry(id: "neighbor", allowed: "neighbor", cues: ["neighbor"], neighbor: true)
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("last-valid.json")
            let badURL = directory.appendingPathComponent("bad-candidate.json")
            let legacyURL = directory.appendingPathComponent("v31-control.json")
            let splitURL = directory.appendingPathComponent("split.json")
            let reassembledURL = directory.appendingPathComponent("reassembled.json")
            let original = try Schema26TestDocument.save([neighbor, main], at: url, version: 32)
            let saved = try LanguageConfiguration.load(from: url)
            let entry = saved.entries[1]
            let description = try XCTUnwrap(entry.description)
            let clauses = try XCTUnwrap(description.clauses)
            var readings = description.clauseReadings
            var selections = readings[2].usageSelections
            selections[0] = .init(restrictionID: "setting", wordID: "give", context: .init(participants: [.addressee: "neighbor-guest"]))
            readings[2] = readings[2].withUsageSelections(selections)
            let field = ["description", "clauseReadings", "2", "usageSelections", "0", "context", "participants", "addressee"]
            XCTAssertThrowsError(try {
                let candidate = try replacing(entry, clauses: clauses, readings: readings)
                try LanguageConfiguration(entries: [saved.entries[0], candidate]).save(to: url)
            }()) { error in
                switch error {
                case let LanguageConfigurationError.invalidField(owner, path, reason):
                    XCTAssertEqual(owner, "question")
                    XCTAssertEqual(path, field)
                    XCTAssertEqual(reason, "unknown participant in this reading")
                default:
                    XCTFail("Expected exact usage validation, got \(error)")
                }
            }
            let indexed = ["data", "1"] + field
            let bad = try Schema26TestDocument.replacing(
                indexed, with: "neighbor-guest", in: Schema26TestDocument.object(from: original)
            )
            try Schema26TestDocument.write(bad, to: badURL)
            Schema26TestDocument.assertInvalid(badURL, owner: "question", path: indexed, reason: "unknown participant in this reading")
            XCTAssertEqual(try Data(contentsOf: url), original)
            let recovered = try LanguageConfiguration.load(from: url)
            XCTAssertEqual(recovered.entries, saved.entries)
            _ = try inspect(recovered.entries[1], cues: ["conversation", "ceremony", nil],
                            acts: [.question, .request, nil], allowed: "conversation")

            let family = LanguageFamilyHierarchy.Family(id: "english", name: "English examples")
            let group = LanguageFamilyHierarchy.LegacyGroup(familyName: "English examples", familyID: family.id)
            let hierarchy = try LanguageFamilyHierarchy(configuration: recovered, families: [family], legacyGroups: [group])
            let splits = try recovered.languages.map { language in
                let split = try hierarchy.selectingVarieties([language.id])
                XCTAssertEqual(split.directMembers(of: family.id)?.map(\.language.id), [language.id])
                _ = try Schema26TestDocument.save(split.configuration.entries, at: splitURL, version: 32)
                let reopened = try LanguageConfiguration.load(from: splitURL)
                XCTAssertEqual(reopened.entries, split.configuration.entries)
                return try LanguageFamilyHierarchy(configuration: reopened, families: split.families, legacyGroups: split.legacyGroups)
            }
            let reassembled = try LanguageFamilyHierarchy.reassembling(splits)
            XCTAssertEqual(reassembled.configuration.languages.map(\.alias), ["English", "English"])
            XCTAssertEqual(reassembled.directMembers(of: family.id)?.map(\.language.id), ["neighbor", "question"])
            XCTAssertEqual(reassembled.configuration.languages.first?.relations, [.init(kind: .dialectOf, targetLanguageID: "question")])
            XCTAssertEqual(try Schema26TestDocument.save(reassembled.configuration.entries, at: reassembledURL, version: 32), original)

            let legacy = try replacing(entry, clauses: clauses.withUsageRestrictions([], links: []),
                                       readings: description.clauseReadings.map { $0.withUsageSelections([]) })
            let legacyBytes = try Schema26TestDocument.save([legacy], at: legacyURL, version: 31)
            let v31 = try LanguageConfiguration.load(from: legacyURL)
            XCTAssertEqual(v31.entries, [legacy])
            let legacyDescription = try XCTUnwrap(v31.entries.first?.description)
            try legacyDescription.clauseReadings.forEach {
                XCTAssertEqual(try legacyDescription.checkSavedUsage(in: $0, language: legacy.language), [])
            }
            XCTAssertEqual(try Schema26TestDocument.save(v31.entries, at: legacyURL, version: 31), legacyBytes)
        }
    }

    func testReopenedContextRotationsAndSharedRuleRevision() throws {
        let neighbor = try makeEntry(id: "neighbor", allowed: "neighbor", cues: ["neighbor"], neighbor: true)
        let acts: [SpeechAct.Kind?] = [.question, .request, nil]
        let labels: [String?] = ["conversation", "ceremony", nil]
        try Schema26TestDocument.withDirectory { directory in
            let url = directory.appendingPathComponent("two-varieties.json")
            try labels.indices.forEach { rotation in
                let cues = labels.indices.map { labels[($0 + rotation) % labels.count] }
                let main = try makeEntry(id: "question", allowed: "conversation", cues: cues)
                try [[main, neighbor], [neighbor, main]].forEach { entries in
                    let initialBytes = try Schema26TestDocument.save(entries, at: url, version: 32)
                    let saved = try LanguageConfiguration.load(from: url)
                    XCTAssertEqual(saved.entries, entries)
                    let index = try XCTUnwrap(saved.entries.firstIndex { $0.language.id == "question" })
                    let other = saved.entries[1 - index]
                    let otherReading = try XCTUnwrap(other.description?.clauseReadings.first)
                    let otherUsage = try XCTUnwrap(other.description).checkSavedUsage(in: otherReading, language: other.language)
                    XCTAssertEqual(otherUsage.map(\.check.outcome), [.fits])
                    XCTAssertEqual(otherUsage.first?.restriction.languageID, "neighbor")
                    let before = try inspect(saved.entries[index], cues: cues, acts: acts, allowed: "conversation")

                    let description = try XCTUnwrap(saved.entries[index].description)
                    let clauses = try XCTUnwrap(description.clauses)
                    let definitions = clauses.usageRestrictions.map { definition in
                        definition.id == "setting" ? setting(for: "question", allowed: "ceremony") : definition
                    }
                    var readings = description.clauseReadings
                    readings[2] = readings[2].withScopeAndActs(speechActs: [.init(clauseID: "main", primary: .request)])
                    var revised = saved.entries
                    revised[index] = try replacing(
                        revised[index], clauses: clauses.withUsageRestrictions(definitions, links: clauses.usageRestrictionLinks), readings: readings
                    )
                    let revisedBytes = try Schema26TestDocument.save(revised, at: url, version: 32)
                    XCTAssertNotEqual(initialBytes, revisedBytes)
                    let reopened = try LanguageConfiguration.load(from: url)
                    XCTAssertEqual(reopened.entries, revised)
                    XCTAssertEqual(reopened.entries[1 - index], neighbor)
                    let updated = try XCTUnwrap(reopened.entries[index].description)
                    XCTAssertEqual(updated.readings, description.readings)
                    XCTAssertEqual(updated.writing, description.writing)
                    XCTAssertEqual(updated.wholeFormsByReadingID, description.wholeFormsByReadingID)
                    XCTAssertEqual(updated.clauseReadings.prefix(2), description.clauseReadings.prefix(2))
                    XCTAssertEqual(updated.clauseReadings[2].withScopeAndActs(), description.clauseReadings[2])
                    let after = try inspect(reopened.entries[index], cues: cues, acts: [.question, .request, .request], allowed: "ceremony")
                    XCTAssertEqual(before.map { $0.last }, after.map { $0.last })
                    let otherAfter = reopened.entries[1 - index]
                    let otherAfterDescription = try XCTUnwrap(otherAfter.description)
                    XCTAssertEqual(try otherAfterDescription.checkSavedUsage(
                        in: XCTUnwrap(otherAfterDescription.clauseReadings.first), language: otherAfter.language
                    ), otherUsage)
                    XCTAssertEqual(try Schema26TestDocument.save(reopened.entries, at: url, version: 32), revisedBytes)
                }
            }
        }
    }
}

private extension IntegratedSavedUsageTests {
    static let sentence = "Could you give it up?"

    func inspect(
        _ entry: LanguageConfiguration.Entry, cues: [String?], acts: [SpeechAct.Kind?], allowed: String
    ) throws -> [[UsageRestrictionCheck]] {
        let description = try XCTUnwrap(entry.description)
        let clauses = try XCTUnwrap(description.clauses)
        let dictionary = try description.dictionaryWithUsageRestrictions(clauses.usageRestrictions, links: clauses.usageRestrictionLinks)
        let give = try XCTUnwrap(dictionary.inspectDictionaryEntry("give"))
        let readingID = try XCTUnwrap(description.readings.first?.id)
        let reading = try XCTUnwrap(dictionary.inspectDictionaryReading(readingID))
        let exact = try XCTUnwrap(give.usageLinks(forFormID: "give"))
        XCTAssertEqual(exact, give.usageLinks)
        XCTAssertEqual(exact.map(\.link.formID), ["give", nil])
        XCTAssertEqual(exact.map(\.restriction), Array(repeating: setting(for: entry.language.id, allowed: allowed), count: 2))
        XCTAssertEqual(give.uses.first?.wholeForm?.spokenPositions, [.init(readingID: readingID, wordIndex: 2)])
        XCTAssertEqual(give.uses.first?.usageLinks, exact)
        XCTAssertEqual(dictionary.lookupDictionarySpeech(["give"]).forms.map(\.usageLinks), [exact])
        let phrase = dictionary.lookupDictionarySpeech(reading.reading.phrase.forms)
        XCTAssertTrue(phrase.forms.isEmpty)
        XCTAssertEqual(phrase.readings, [reading])
        let spelling = try XCTUnwrap(dictionary.lookupDictionarySpelling(Self.sentence, in: "latin").first)
        XCTAssertEqual(spelling.links.map(\.scope), [.reading])
        XCTAssertEqual(spelling.links.compactMap(\.reading), [reading])
        XCTAssertEqual(reading.expressionUses.map(\.interpretationIndex), Array(acts.indices))
        XCTAssertEqual(reading.expressionUses.map(\.resolvedUse.sense.id), Array(repeating: "abandon", count: acts.count))
        XCTAssertTrue(reading.expressionUses.allSatisfy {
            $0.componentUses.first?.form?.id == "give" && $0.componentUses.first?.usageLinks == exact &&
                $0.resolvedUse.arguments.map(\.argument.realization) == [.overt(.word("it"))]
        })

        XCTAssertEqual(description.clauseReadings.count, acts.count)
        return try description.clauseReadings.enumerated().map { index, interpretation in
            let act = try XCTUnwrap(description.resolveSavedSpeechActs(in: interpretation, language: entry.language).first)
            XCTAssertEqual(act.primary, acts[index])
            XCTAssertEqual(act.form, .interrogative)
            XCTAssertEqual(act.construction?.syntax.outcome, .fits)
            XCTAssertTrue(interpretation.scopeBindings.isEmpty)
            let scope = try XCTUnwrap(description.resolveSavedScopes(in: interpretation, language: entry.language).first)
            XCTAssertEqual(scope.scope, .unspecified)
            XCTAssertEqual(scope.event.roles.map(\.participant.id), ["listener", "effort"])
            XCTAssertEqual(scope.event.roles.map(\.argument?.id), ["subject", "theme"])
            let checks = try description.checkSavedUsage(in: interpretation, language: entry.language)
            let outcome = cues[index].map { $0 == allowed ? UsageCheck.Outcome.fits : .conflicts } ?? .insufficientInformation
            XCTAssertEqual(checks.map(\.check.outcome), [outcome, .unconstrained])
            XCTAssertEqual(checks.first?.check.requirementChecks.map(\.observedValue), [cues[index]])
            XCTAssertEqual(checks.first?.check.participants[.addressee]?.id, "listener")
            XCTAssertEqual(checks.first?.links, exact.map(\.link))
            return checks
        }
    }

    func makeEntry(id: String, allowed: String, cues: [String?], neighbor: Bool = false) throws -> LanguageConfiguration.Entry {
        let fixture = try SavedScopeAndActsFixture(languageID: id)
        let sample = try fixture.givingUp(mixed: true)
        let question = sample.reading
        let reading = question.grammarReading
        let relations: [LanguageRelation] = neighbor ? [.init(kind: .dialectOf, targetLanguageID: "question")] : []
        var language = try Language(id: id, name: id, phonologicalForms: fixture.language.phonologicalForms,
                                    phonology: fixture.language.phonology, relations: relations)
        language.alias = "English"
        let rule = setting(for: id, allowed: allowed)
        let link = UsageRestriction.Link(languageID: id, restrictionID: rule.id, entryID: "give", formID: "give")
        let particle = UsageRestriction(id: "particle", languageID: id, requirements: [])
        let rules = neighbor ? [rule] : [rule, particle]
        let links: [UsageRestriction.Link] = neighbor ? [link] : [
            link, .init(languageID: id, restrictionID: rule.id, entryID: "give"),
            .init(languageID: id, restrictionID: particle.id, entryID: "up")
        ]
        let clauses = try fixture.clauses.withUsageRestrictions(rules, links: links)
        let participants = neighbor ? question.participants + [.init(id: "neighbor-guest")] : question.participants
        let interpretation = ClauseReading.withConstructionSelections(
            grammarReading: reading, clauses: question.clauses, phrases: question.phrases, events: question.events,
            participants: participants, wordOrder: question.wordOrder, constructionSelections: question.constructionSelections
        ).withMeaningSelections(expressionUses: question.expressionUses, eventBindings: question.eventBindings)
        let acts: [SpeechAct.Kind?] = neighbor ? [.request] : [.question, .request, nil]
        let readings = zip(cues, acts).map { cue, primary in
            let main = UsageRestriction.Selection(
                restrictionID: rule.id, wordID: "give",
                context: .init(register: cue, participants: [.addressee: neighbor ? "neighbor-guest" : "listener"])
            )
            return interpretation
                .withScopeAndActs(speechActs: primary.map { [.init(clauseID: "main", primary: $0)] } ?? [])
                .withUsageSelections(neighbor ? [main] : [main, .init(restrictionID: particle.id, wordID: "up", context: .init())])
        }
        let coverage = [reading.id: sample.wholeForms]
        let writing = try WritingDescription.withWholeFormCoverage(
            language: language, words: clauses.words, systems: [.init(id: "latin", spellings: [.init(id: "sentence", text: Self.sentence)])],
            readings: [reading], links: [.init(id: "written", systemID: "latin", spellingID: "sentence", grammaticalReadingID: reading.id)],
            wholeFormsByReadingID: coverage
        )
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, clauses: clauses, readings: [reading], clauseReadings: readings, writing: writing,
            wholeFormsByReadingID: coverage
        )
        return try .init(language: language, description: description, familyName: "English examples")
    }

    func replacing(
        _ entry: LanguageConfiguration.Entry, clauses: ClauseStructure, readings: [ClauseReading]
    ) throws -> LanguageConfiguration.Entry {
        let old = try XCTUnwrap(entry.description)
        let description = try LanguageDescription.withWholeFormCoverage(
            language: entry.language, clauses: clauses, readings: old.readings, clauseReadings: readings,
            writing: old.writing, wholeFormsByReadingID: old.wholeFormsByReadingID
        )
        return try .init(language: entry.language, description: description, familyName: entry.familyName)
    }

    func setting(for languageID: String, allowed: String) -> UsageRestriction {
        .init(id: "setting", languageID: languageID, requirements: [.init(.register, allowedValues: [allowed])])
    }
}
