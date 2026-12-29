import LingvaKit
import XCTest

final class RealizationExceptionTests: XCTestCase {
    func testAdditionalPastOfLearnKeepsRegularFormAndStaysInItsOwnVariety() throws {
        let spoken = try [
            PhonologicalForm(id: "learned", syllables: [.init(coda: ["n", "d"], nucleus: ["ɜ"], onset: ["l"], stress: .unannotated)]),
            PhonologicalForm(id: "learnt", syllables: [.init(coda: ["n", "t"], nucleus: ["ɜ"], onset: ["l"], stress: .unannotated)])
        ]
        let local = try language(id: "english-a", spoken: spoken)
        let sibling = try language(id: "english-b", spoken: spoken)
        let learn = WordEntry.withParadigm(
            id: "learn", senses: [], forms: spoken.map { .init(id: $0.id, phonologicalFormIDs: [$0.id]) },
            cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["learned", "learnt"])]
        )
        let rules: [Rule] = [.init(id: "regular", category: "tense", value: "past", expected: .overt(phonemeIDs: ["d"]))]
        let localWords = try structure(local, entries: [learn], rules: rules, exceptions: [
            exception("learned-alternative", entry: "learn", cell: "past", form: "learnt", effect: .additional)
        ])
        let siblingWords = try structure(sibling, entries: [learn], rules: rules, exceptions: [])
        let localReadings = try ["learned", "learnt"].map { id in
            try reading(local, speech: id, reference: .selectingCell(entryID: "learn", cellID: "past", formID: id),
                        features: ["tense": linked("past")], markedLength: 1)
        }
        let siblingReading = try reading(
            sibling, speech: "learnt", reference: .selectingCell(entryID: "learn", cellID: "past", formID: "learnt"),
            features: ["tense": linked("past")], markedLength: 1
        )
        let configuration = try LanguageConfiguration(entries: [
            .init(language: local, description: .init(language: local, words: localWords, readings: localReadings), familyName: "English"),
            .init(language: sibling, description: .init(language: sibling, words: siblingWords, readings: [siblingReading]), familyName: "English")
        ])
        XCTAssertEqual(configuration.families.map(\.id), ["English"])
        XCTAssertEqual(configuration.families.first?.members.map(\.id), [local.id, sibling.id])

        let regular = try checked(localWords, localReadings[0], in: local, outcome: .fits, base: .fits)
        XCTAssertEqual(regular.reason, .regular)
        let addition = try checked(localWords, localReadings[1], in: local, outcome: .licensedByException,
                                   base: .conflicts, contributing: ["learned-alternative"])
        XCTAssertEqual(addition.reason, .licensedByException)
        XCTAssertEqual(addition.regular.reason, .phonemeMismatch)
        XCTAssertEqual(addition.regular.target.cell?.value, "past")
        XCTAssertEqual(addition.regular.target.occurrence.path, ["words", "0", "features", "tense"])
        switch addition.regular.observed {
        case let .overt(evidence): XCTAssertEqual(evidence.phonemeIDs, ["t"])
        default: XCTFail("Expected the realizer linked in the reading")
        }
        _ = try checked(siblingWords, siblingReading, in: sibling, outcome: .conflicts, base: .conflicts)
        XCTAssertThrowsError(try localWords.checkRealizationWithExceptions(ruleID: "regular", on: "word", in: siblingReading, using: sibling)) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, ["languageID"])
        }
    }

    func testConditionalScopeCannotCompleteAnIncompatibleStoredBundle() throws {
        let local = try syntheticLanguage()
        let marker = Grammar.Morpheme.withLicensedBundles(id: "marker", licensedBundles: [["number": "pl", "register": "formal"]])
        let form = WordForm(id: "alternate", features: ["number": .init(value: .specified("pl"), realization: .morpheme("ending"))],
                            morphemes: markerParts)
        let entry = paradigm(forms: [form])
        let formal = rule(when: ["register": "formal"])
        let informal = rule(when: ["register": "informal"])
        _ = try structure(local, entries: [entry], rules: [formal], exceptions: [exception("possible")], marker: marker)
        assertInvalid(["realizationExceptions", "0", "ruleID"]) {
            try structure(local, entries: [entry], rules: [informal], exceptions: [exception("impossible")], marker: marker)
        }
    }

    func testDeclarationsRejectInvalidReferencesAndScopeAtTheirFields() throws {
        let local = try syntheticLanguage()
        let ordinary = WordForm(id: "ordinary", features: ["register": .init(value: .specified("informal"))])
        let entry = paradigm(forms: [ordinary, .init(id: "alternate"), .init(id: "unlinked")], cells: [
            .init(id: "cell-a", values: ["number": "pl"], formIDs: ["ordinary", "alternate"]),
            .init(id: "singular", values: ["number": "sg"], formIDs: ["ordinary"]),
            .init(id: "closed", values: ["number": "pl", "series": "a"], availability: .unavailable)
        ])
        let sibling = paradigm(id: "other", forms: [.init(id: "other-form")])
        let rules = [
            rule(), rule(id: "formal", when: ["register": "formal"]),
            Rule(id: "other-only", category: "number", value: "pl", entryIDs: ["other"], expected: .zero)
        ]
        let valid = exception("ok")
        let invalid: [([Exception], [String])] = [
            ([exception("")], ["0", "id"]),
            ([valid, valid], ["1", "id"]),
            ([exception("bad", entry: "missing")], ["0", "entryID"]),
            ([exception("bad", cell: "missing")], ["0", "cellID"]),
            ([exception("bad", cell: "closed")], ["0", "cellID"]),
            ([exception("bad", form: "other-form")], ["0", "formID"]),
            ([exception("bad", form: "unlinked")], ["0", "formID"]),
            ([exception("bad", rule: "missing")], ["0", "ruleID"]),
            ([exception("bad", rule: "other-only")], ["0", "entryID"]),
            ([exception("bad", cell: "singular", form: "ordinary")], ["0", "cellID"]),
            ([exception("bad", form: "ordinary", rule: "formal")], ["0", "formID"]),
            ([valid, exception("repeat")], ["1", "formID"]),
            ([valid, exception("contrary", effect: .additional)], ["1", "effect"])
        ]
        invalid.forEach { exceptions, field in
            assertInvalid(["realizationExceptions"] + field) {
                try structure(local, entries: [entry, sibling], rules: rules, exceptions: exceptions)
            }
        }
    }

    func testExceptionsCombineInStableOrderAndStayWithinEntryCellAndRule() throws {
        let local = try syntheticLanguage()
        let storedIDs = ["ordinary", "alternate", "addition", "second-alternate"]
        let forms = storedIDs.map { WordForm(id: $0) }
        let entries = [paradigm(forms: forms), paradigm(id: "other", forms: forms)]
        let exceptions = [
            exception("z-replacement"), exception("a-replacement", form: "second-alternate"),
            exception("addition", form: "addition", effect: .additional)
        ]
        let rules = [rule(), rule(id: "other-rule")]
        let forward = try structure(local, entries: entries, rules: rules, exceptions: exceptions)
        let reverse = try structure(local, entries: entries, rules: rules, exceptions: Array(exceptions.reversed()))
        let blockers = ["a-replacement", "z-replacement"]
        let cases: [(String, String, String, String, Check.Outcome, [String])] = [
            ("entry", "cell-a", "ordinary", "regular", .conflicts, blockers),
            ("entry", "cell-a", "alternate", "regular", .licensedByException, ["z-replacement"]),
            ("entry", "cell-a", "second-alternate", "regular", .licensedByException, ["a-replacement"]),
            ("entry", "cell-a", "addition", "regular", .licensedByException, ["addition"]),
            ("entry", "cell-b", "ordinary", "regular", .fits, []),
            ("other", "cell-a", "ordinary", "regular", .fits, []),
            ("entry", "cell-a", "ordinary", "other-rule", .fits, [])
        ]
        try cases.forEach { entry, cell, form, rule, outcome, contributing in
            let sample = try reading(local, reference: .selectingCell(entryID: entry, cellID: cell, formID: form),
                                     features: ["number": linked("pl")], markedLength: 1)
            let first = try checked(forward, sample, in: local, rule: rule, outcome: outcome, base: .fits, contributing: contributing)
            let second = try reverse.checkRealizationWithExceptions(ruleID: rule, on: "word", in: sample, using: local)
            XCTAssertEqual(first, second)
        }
    }

    func testIncompleteStoredAdditionAndReplacementDoNotLicenseOrSuppress() throws {
        let local = try syntheticLanguage()
        let marker = Grammar.Morpheme.withLicensedBundles(id: "marker", licensedBundles: [["number": "pl"]])
        let complete = WordForm(id: "complete", features: [
            "number": .init(value: .specified("pl"), realization: .morpheme("ending"))
        ], morphemes: markerParts)
        let incomplete = WordForm(id: "alternate", features: ["number": .init(value: .specified("pl"))], morphemes: markerParts)
        let entry = paradigm(forms: [.init(id: "ordinary"), incomplete, complete])

        try [Exception.Effect.additional, .replacement].forEach { effect in
            let draft = exception("draft", effect: effect)
            let words = try structure(local, entries: [entry], rules: [rule()], exceptions: [draft], marker: marker)
            let competing = try structure(local, entries: [entry], rules: [rule()],
                                          exceptions: [draft, exception("block", form: "complete")], marker: marker)
            let regularFeatures = ["number": linked("pl")]
            let ordinary = try reading(local, reference: .selectingCell(entryID: "entry", cellID: "cell-a", formID: "ordinary"),
                                       features: regularFeatures, markedLength: 1)
            let attempt = try reading(local, speech: "contrary",
                                      reference: .selectingCell(entryID: "entry", cellID: "cell-a", formID: "alternate"),
                                      features: regularFeatures, markedLength: 1)
            let independentFit = try reading(local, reference: .selectingCell(entryID: "entry", cellID: "cell-a", formID: "alternate"),
                                             features: regularFeatures, markedLength: 1)
            _ = try checked(words, ordinary, in: local, outcome: .fits, base: .fits, unresolved: ["draft"])
            _ = try checked(words, independentFit, in: local, outcome: .fits, base: .fits, unresolved: ["draft"])
            let unresolved = try checked(words, attempt, in: local, outcome: .insufficientInformation, base: .conflicts, unresolved: ["draft"])
            XCTAssertEqual(unresolved.reason, .unresolvedException)
            XCTAssertEqual(unresolved.regular.target.form?.feature?.realization, .unasserted)
            XCTAssertEqual(unresolved.regular.target.occurrence.feature?.realization, .morpheme("marker-token"))
            _ = try checked(competing, ordinary, in: local, outcome: .conflicts, base: .fits, contributing: ["block"], unresolved: ["draft"])
            let closed = try checked(competing, independentFit, in: local, outcome: .insufficientInformation, base: .fits,
                                     contributing: ["block"], unresolved: ["draft"])
            XCTAssertEqual(closed.reason, .unresolvedException)
        }
    }

    func testLegacyInitializersAndRuleFactoriesRemainCallable() throws {
        let local = try syntheticLanguage()
        let grammar = try Grammar(languageID: local.id, categories: ["number": ["pl"]], morphemes: [.init(id: "stem")])
        let initializer = WordStructure.init
        let withFeatures = WordStructure.withFeatureRules
        let withRealization = WordStructure.withRealizationRules
        let original = try initializer(grammar, [], [], [])
        XCTAssertEqual(original, try withFeatures(grammar, [], [], [], []))
        XCTAssertEqual(original, try withRealization(grammar, [], [], [], [], []))
        let words = try withRealization(grammar, [], [], [], [], [rule()])
        let regularCheck = words.checkRealization
        let standalone = try reading(local, features: ["number": .init(value: .specified("pl"), realization: .zero)])
        XCTAssertEqual(try regularCheck("regular", "word", standalone, local).outcome, .conflicts)
    }

    func testMissingSelectionsDoNotInferACellOrAForm() throws {
        let local = try syntheticLanguage()
        let sheep = WordEntry.withParadigm(
            id: "sheep", senses: [], forms: [.init(id: "sheep"), .init(id: "alternate")],
            cells: [
                .init(id: "plural", values: ["number": "pl"], formIDs: ["sheep", "alternate"]),
                .init(id: "singular", values: ["number": "sg"], formIDs: ["sheep"])
            ]
        )
        let words = try structure(local, entries: [sheep], rules: [rule()], exceptions: [
            exception("replacement", entry: "sheep", cell: "plural")
        ])
        let bare = try reading(local, reference: .init(entryID: "sheep", formID: "sheep"))
        let inspection = try words.inspectParadigm(on: "word", in: bare)
        XCTAssertNil(inspection.selectedCell)
        XCTAssertEqual(inspection.candidates.map(\.id), ["plural", "singular"])
        _ = try checked(words, bare, in: local, outcome: .insufficientInformation, base: .insufficientInformation)
        let references: [Reference?] = [
            nil, .init(entryID: "sheep"), .init(entryID: "sheep", formID: "sheep"),
            .selectingCell(entryID: "sheep", cellID: "plural")
        ]
        try references.forEach { reference in
            let sample = try reading(local, reference: reference, features: ["number": linked("pl")], markedLength: 1)
            let result = try checked(words, sample, in: local, outcome: .fits, base: .fits)
            XCTAssertEqual(result.reason, .missingSelection)
        }
    }

    func testOrderExceptionsAndAgreementAreIndependentOfRealizationExceptions() throws {
        let local = try syntheticLanguage()
        let grammar = try Grammar(languageID: local.id, categories: ["number": ["pl"]], morphemes: [
            .init(id: "stem"), .init(id: "marker"), .init(id: "possessive")
        ])
        let morphemes: [WordForm.Morpheme] = markerParts + [.init(id: "possessive", morphemeID: "possessive")]
        let stored = WordEntry(id: "ev", senses: [], forms: [
            .init(id: "evleri", features: ["number": .init(value: .specified("pl"))],
                  morphemes: morphemes, order: ["stem", "ending", "possessive"]),
            .init(id: "eviler", features: ["number": .init(value: .specified("pl"))],
                  morphemes: morphemes, order: ["stem", "possessive", "ending"])
        ])
        let subject = paradigm(forms: [.init(id: "ordinary"), .init(id: "alternate")], cells: [
            .init(id: "cell-a", values: ["number": "pl"], formIDs: ["ordinary", "alternate"])
        ])
        let words = try WordStructure.withRealizationExceptions(
            grammar: grammar, entries: [subject, stored],
            patterns: [.init(id: "plural-before-possessive", order: .before("marker", "possessive"))],
            exceptions: [.init(id: "old-order-exception", entryID: "ev", formID: "eviler", patternID: "plural-before-possessive", effect: .additional)],
            realizationRules: [rule()], realizationExceptions: [exception("replacement")]
        )
        let oldFit = try words.check(entryID: "ev", formID: "evleri", patternID: "plural-before-possessive")
        XCTAssertEqual(oldFit, .init(outcome: .fits, patternOutcome: .fits))
        let oldException = try words.check(entryID: "ev", formID: "eviler", patternID: "plural-before-possessive")
        XCTAssertEqual(oldException, .init(outcome: .licensedByException, patternOutcome: .conflicts, exceptionIDs: ["old-order-exception"]))

        let reference = Reference.selectingCell(entryID: "entry", cellID: "cell-a", formID: "ordinary")
        let noun = Reading.Word.withLexicalReference(id: "word", reference: reference, features: ["number": linked("pl")])
        let verb = Reading.Word.withFeatures(id: "predicate", features: ["number": .init(value: .specified("pl"))])
        let phrase = try PhonologicalPhrase(id: "clause", forms: ["token", "token"], boundaries: [.word])
        let sentence = Reading(id: "sentence", languageID: local.id, phrase: phrase, words: [noun, verb], morphemes: [
            .init(id: "stem-token", morphemeID: "stem", grammaticalWordID: noun.id,
                  spans: [.init(wordIndex: 0, segments: 0..<1)]),
            .init(id: "marker-token", morphemeID: "marker", grammaticalWordID: noun.id,
                  spans: [.init(wordIndex: 0, segments: 1..<2)]),
            .init(id: "predicate-token", morphemeID: "stem", grammaticalWordID: verb.id,
                  spans: [.init(wordIndex: 1, segments: 0..<2)])
        ])
        _ = try checked(words, sentence, in: local, outcome: .conflicts, base: .fits, contributing: ["replacement"])
        let clauses = try ClauseStructure(words: words, relationIDs: ["subject"], roleIDs: [], constructions: [
            .init(id: "agree", agreement: .init(categories: ["number"], controllers: [.init(relationID: "subject")]))
        ])
        let clause = ClauseReading(grammarReading: sentence, clauses: [
            .init(id: "clause", predicateWordID: verb.id, constructionID: "agree", arguments: [
                .init(id: "subject", relationID: "subject", realization: .overt(.word(noun.id)))
            ], argumentsComplete: true)
        ])
        XCTAssertEqual(try clauses.checkAgreement(in: clause, clauseID: "clause"),
                       .init(outcome: .fits, source: .argument("subject"), expected: ["number": "pl"]))
    }

    func testReadingConditionsCannotCompleteTheStoredException() throws {
        let local = try syntheticLanguage()
        let entry = paradigm(forms: [.init(id: "ordinary"), .init(id: "alternate")])
        let words = try structure(local, entries: [entry], rules: [rule(when: ["register": "formal"])], exceptions: [exception("draft")])
        let reference = Reference.selectingCell(entryID: "entry", cellID: "cell-a", formID: "alternate")
        let formal = try reading(local, speech: "contrary", reference: reference,
                                 features: ["number": linked("pl"), "register": .init(value: .specified("formal"))], markedLength: 1)
        let candidate = try checked(words, formal, in: local, outcome: .insufficientInformation, base: .conflicts, unresolved: ["draft"])
        let condition = try XCTUnwrap(candidate.regular.conditions.first { $0.evidence.endpoint.category == "register" })
        XCTAssertEqual(condition.evidence.occurrence.feature?.value, .specified("formal"))
        XCTAssertNil(condition.evidence.form?.feature)
        XCTAssertNil(condition.evidence.cell?.value)

        let informal = try reading(local, reference: reference,
                                    features: ["number": linked("pl"), "register": .init(value: .specified("informal"))], markedLength: 1)
        let excluded = try checked(words, informal, in: local, outcome: .notApplicable, base: .notApplicable)
        XCTAssertEqual(excluded.reason, .regularScope)
        let missing = try reading(local, reference: reference, features: ["number": linked("pl")], markedLength: 1)
        let unresolved = try checked(words, missing, in: local, outcome: .insufficientInformation, base: .insufficientInformation)
        XCTAssertEqual(unresolved.reason, .regularScope)
        XCTAssertEqual(unresolved.regular.reason, .unresolvedScope)
    }

    func testReplacementCanLicenseWholeMiceAndBlockAnOrdinaryPeer() throws {
        let spoken = try [
            PhonologicalForm(id: "mice", syllables: [.init(coda: ["s"], nucleus: ["aɪ"], onset: ["m"], stress: .unannotated)]),
            PhonologicalForm(id: "mouses", syllables: [
                .init(nucleus: ["aʊ"], onset: ["m"], stress: .unannotated),
                .init(coda: ["z"], nucleus: ["ɪ"], onset: ["s"], stress: .unannotated)
            ])
        ]
        let local = try language(id: "english", spoken: spoken)
        let mouse = WordEntry.withParadigm(
            id: "mouse", senses: [], forms: spoken.map { .init(id: $0.id, phonologicalFormIDs: [$0.id]) },
            cells: [.init(id: "plural", values: ["number": "pl"], formIDs: ["mice", "mouses"])]
        )
        let words = try structure(local, entries: [mouse],
                                  rules: [.init(id: "regular", category: "number", value: "pl", expected: .overt(phonemeIDs: ["ɪ", "z"]))],
                                  exceptions: [exception("mouse-plural", entry: "mouse", cell: "plural", form: "mice")])
        let whole = try reading(local, speech: "mice", reference: .selectingCell(entryID: "mouse", cellID: "plural", formID: "mice"))
        let exception = try checked(words, whole, in: local, outcome: .licensedByException, base: .insufficientInformation,
                                    contributing: ["mouse-plural"])
        XCTAssertEqual(exception.regular.observed, .unresolved)
        XCTAssertNil(exception.regular.target.occurrence.feature)
        XCTAssertNil(exception.regular.target.form?.feature)
        XCTAssertEqual(exception.regular.target.cell?.value, "pl")
        let reference = Reference.selectingCell(entryID: "mouse", cellID: "plural", formID: "mouses")
        let regular = try reading(local, speech: "mouses", reference: reference, features: ["number": linked("pl")], markedLength: 2)
        let blocked = try checked(words, regular, in: local, outcome: .conflicts, base: .fits, contributing: ["mouse-plural"])
        XCTAssertEqual(blocked.reason, .replacementBlocks)
        let noMarkerEvidence = try reading(local, speech: "mouses", reference: reference)
        _ = try checked(words, noMarkerEvidence, in: local, outcome: .conflicts, base: .insufficientInformation,
                        contributing: ["mouse-plural"])
    }

    func testScopedReplacementRejectsDanglingSpokenFormReferences() throws {
        let current = try syntheticLanguage()
        let token = try XCTUnwrap(current.phonologicalForms["token"])
        let contrary = try XCTUnwrap(current.phonologicalForms["contrary"])
        let renamed = try PhonologicalForm(id: "renamed", syllables: contrary.syllables)
        let stale = try Language(id: current.id, name: current.name, phonologicalForms: [token.id: token, renamed.id: renamed],
                                 phonology: current.phonology)
        let reference = Reference.selectingCell(entryID: "entry", cellID: "cell-a", formID: "ordinary")
        let features = ["number": linked("pl")]
        let ordinary = try reading(current, reference: reference, features: features, markedLength: 1)
        let otherCell = try reading(stale, reference: .selectingCell(entryID: "entry", cellID: "cell-b", formID: "ordinary"),
                                    features: features, markedLength: 1)
        let invalid = try reading(stale, reference: reference, features: ["number": linked("pl", to: "unknown-token")], markedLength: 1)

        try [["contrary"], ["token", "contrary"]].forEach { spokenIDs in
            let entry = paradigm(forms: [
                .init(id: "ordinary", phonologicalFormIDs: ["token"]),
                .init(id: "alternate", phonologicalFormIDs: spokenIDs)
            ])
            let words = try structure(current, entries: [entry], rules: [rule(), rule(id: "other-rule")], exceptions: [exception("block")])
            _ = try LanguageDescription(language: current, words: words, readings: [ordinary])
            _ = try checked(words, ordinary, in: current, outcome: .conflicts, base: .fits, contributing: ["block"])
            XCTAssertEqual(try words.checkRealization(ruleID: "regular", on: "word", in: ordinary, using: stale).outcome, .fits)
            let path = ["entries", "0", "forms", "1", "phonologicalFormIDs", String(spokenIDs.count - 1)]
            assertInvalid(path) {
                try words.checkRealizationWithExceptions(ruleID: "regular", on: "word", in: ordinary, using: stale)
            }
            XCTAssertThrowsError(try LanguageDescription(language: stale, words: words, readings: [ordinary])) { error in
                switch error {
                case let LanguageConfigurationError.invalidField(languageID, field, reason):
                    XCTAssertEqual(languageID, current.id)
                    XCTAssertEqual(field, ["description", "words"] + path)
                    XCTAssertEqual(reason, "unknown phonological form `contrary`")
                default: XCTFail("Expected a form reference error, got \(error)")
                }
            }
            _ = try checked(words, otherCell, in: stale, outcome: .fits, base: .fits)
            _ = try checked(words, ordinary, in: stale, rule: "other-rule", outcome: .fits, base: .fits)
            assertInvalid(["words", "0", "features", "number", "realization"]) {
                try words.checkRealizationWithExceptions(ruleID: "regular", on: "word", in: invalid, using: stale)
            }
        }
    }

    func testValidationErrorsSurviveBeforeExceptionEvaluation() throws {
        let local = try syntheticLanguage()
        let marker = Grammar.Morpheme.withLicensedBundles(id: "marker", licensedBundles: [["number": "pl"]])
        let words = try structure(local, entries: [paradigm(forms: [.init(id: "alternate")])],
                                  rules: [rule()], exceptions: [exception("replacement")], marker: marker)
        let selected = Reference.selectingCell(entryID: "entry", cellID: "cell-a", formID: "alternate")
        let missingLink = try reading(local, reference: selected, features: ["number": .init(value: .specified("pl"))], markedLength: 1)
        let foreign = try reading(local, reference: .selectingCell(entryID: "entry", cellID: "cell-a", formID: "foreign"))
        let contradiction = try reading(local, reference: selected, features: ["number": .init(value: .specified("sg"))])
        let fullyCovered = try reading(local, reference: selected)
        let gap = Reading(id: fullyCovered.id, languageID: local.id, phrase: fullyCovered.phrase, words: fullyCovered.words, morphemes: [
            .init(id: "stem-token", morphemeID: "stem", grammaticalWordID: "word", spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
        try [missingLink, foreign, contradiction, gap].forEach { sample in
            let baseError = try XCTUnwrap(thrownError { try words.checkRealization(ruleID: "regular", on: "word", in: sample, using: local) })
            let exceptionError = try XCTUnwrap(thrownError {
                try words.checkRealizationWithExceptions(ruleID: "regular", on: "word", in: sample, using: local)
            })
            XCTAssertEqual(String(reflecting: baseError), String(reflecting: exceptionError))
        }
    }
}

private extension RealizationExceptionTests {
    typealias Check = WordStructure.Check
    typealias Exception = WordStructure.RealizationException
    typealias Feature = PreparedGrammaticalReading.Feature
    typealias Reading = PreparedGrammaticalReading
    typealias Reference = PreparedGrammaticalReading.Word.LexicalReference
    typealias Rule = WordStructure.RealizationRule

    var markerParts: [WordForm.Morpheme] { [.init(id: "stem", morphemeID: "stem"), .init(id: "ending", morphemeID: "marker")] }

    func assertInvalid<Result>(_ field: [String], file: StaticString = #filePath, line: UInt = #line, _ body: () throws -> Result) {
        XCTAssertThrowsError(try body(), file: file, line: line) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, field, file: file, line: line)
        }
    }

    @discardableResult
    func checked(
        _ words: WordStructure, _ reading: Reading, in language: Language, rule: String = "regular", outcome: Check.Outcome,
        base: WordStructure.RealizationCheck.Outcome, contributing: [String] = [], unresolved: [String] = [],
        file: StaticString = #filePath, line: UInt = #line
    ) throws -> WordStructure.RealizationExceptionCheck {
        let result = try words.checkRealizationWithExceptions(ruleID: rule, on: "word", in: reading, using: language)
        XCTAssertEqual(result.regular, try words.checkRealization(ruleID: rule, on: "word", in: reading, using: language), file: file, line: line)
        XCTAssertEqual(result.regular.outcome, base, file: file, line: line)
        XCTAssertEqual(result.outcome, outcome, file: file, line: line)
        XCTAssertEqual(result.exceptionIDs, contributing, file: file, line: line)
        XCTAssertEqual(result.unresolvedExceptionIDs, unresolved, file: file, line: line)
        return result
    }

    func exception(
        _ id: String, entry: String = "entry", cell: String = "cell-a", form: String = "alternate",
        rule: String = "regular", effect: Exception.Effect = .replacement
    ) -> Exception {
        .init(id: id, entryID: entry, cellID: cell, formID: form, ruleID: rule, effect: effect)
    }

    func language(id: String, spoken: [PhonologicalForm]) throws -> Language {
        let nuclei = Set(spoken.flatMap { $0.syllables.flatMap(\.nucleus) })
        let consonants = Set(spoken.flatMap { $0.syllables.flatMap { $0.onset + $0.coda } }).subtracting(nuclei)
        // The test compares supplied phoneme IDs. Inventory feature records are placeholders.
        let vowel = Vowel(initialQuality: .init(height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked))
        let consonant = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        let phonemes = nuclei.map {
            Phoneme(id: $0, kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: .unmarked)
        } + consonants.map {
            Phoneme(id: $0, kind: .consonant(consonant), phonation: .voiceless, nasality: .oral, quantity: .unmarked)
        }
        return try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: spoken.map { ($0.id, $0) }),
                            phonology: Phonology(phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) })))
    }

    func linked(_ value: String, to id: String = "marker-token") -> Feature { .init(value: .specified(value), realization: .morpheme(id)) }

    func paradigm(id: String = "entry", forms: [WordForm], cells: [WordEntry.ParadigmCell]? = nil) -> WordEntry {
        .withParadigm(id: id, senses: [], forms: forms, cells: cells ?? [
            .init(id: "cell-a", values: ["number": "pl", "series": "a"], formIDs: forms.map(\.id)),
            .init(id: "cell-b", values: ["number": "pl", "series": "b"], formIDs: forms.map(\.id))
        ])
    }

    func reading(
        _ local: Language, speech: String = "token", reference: Reference? = nil,
        features: [String: Feature] = [:], markedLength: Int = 0
    ) throws -> Reading {
        let spoken = try XCTUnwrap(local.phonologicalForms[speech])
        let count = spoken.syllables.reduce(0) { $0 + $1.onset.count + $1.nucleus.count + $1.coda.count }
        let stemLength = count - markedLength
        let word: Reading.Word = reference.map { .withLexicalReference(id: "word", reference: $0, features: features) }
            ?? .withFeatures(id: "word", features: features)
        let stem = Reading.MorphemeOccurrence(id: "stem-token", morphemeID: "stem", grammaticalWordID: word.id,
                                              spans: [.init(wordIndex: 0, segments: 0..<stemLength)])
        let marker = Reading.MorphemeOccurrence(id: "marker-token", morphemeID: "marker", grammaticalWordID: word.id,
                                                spans: [.init(wordIndex: 0, segments: stemLength..<count)])
        return try Reading(id: speech, languageID: local.id, phrase: .init(id: speech, forms: [speech], boundaries: []),
                           words: [word], morphemes: markedLength == 0 ? [stem] : [stem, marker])
    }

    func rule(id: String = "regular", when: [String: String] = [:]) -> Rule {
        .init(id: id, category: "number", value: "pl", when: when, expected: .overt(phonemeIDs: ["s"]))
    }

    func structure(
        _ local: Language, entries: [WordEntry], rules: [Rule], exceptions: [Exception], marker: Grammar.Morpheme = .init(id: "marker")
    ) throws -> WordStructure {
        let grammar = try Grammar(languageID: local.id,
                                  categories: ["number": ["pl", "sg"], "series": ["a", "b"], "register": ["formal", "informal"], "tense": ["past"]],
                                  morphemes: [.init(id: "stem"), marker])
        return try .withRealizationExceptions(grammar: grammar, entries: entries, realizationRules: rules, realizationExceptions: exceptions)
    }

    func syntheticLanguage() throws -> Language {
        try language(id: "fixture", spoken: [
            .init(id: "token", syllables: [.init(coda: ["s"], nucleus: ["a"], stress: .unannotated)]),
            .init(id: "contrary", syllables: [.init(coda: ["z"], nucleus: ["a"], stress: .unannotated)])
        ])
    }

    func thrownError<Result>(from body: () throws -> Result) -> (any Error)? {
        do {
            _ = try body()
            return nil
        } catch {
            return error
        }
    }
}
