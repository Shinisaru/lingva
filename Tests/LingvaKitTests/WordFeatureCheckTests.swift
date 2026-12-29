import LingvaKit
import XCTest

final class WordFeatureCheckTests: XCTestCase {
    func testCombinedScopePrecedesInScopeConflicts() throws {
        let words = try possession()
        let dog = selected("dog", form: "dog")
        let cat = selected("cat", form: "cat-sg")
        let sample = try reading(words: [dog, cat])
        let left = WordStructure.FeatureEndpoint(wordID: "dog", category: "possessor-number")
        let right = WordStructure.FeatureEndpoint(wordID: "cat", category: "possessor-number")
        let cases: [([String: Set<String>], Comparison.Relationship, Outcome)] = [
            (["possessed-number": ["pl"]], .unknown, .notApplicable),
            (["owner-count": ["one"]], .differentGroups, .notApplicable),
            (["owner-count": ["one"]], .sameGroup, .insufficientInformation),
            (["possessed-number": ["sg"]], .sameGroup, .conflicts)
        ]
        try cases.forEach { conditions, relationship, expected in
            let rule = Rule(id: "dog", when: conditions, require: "possessed-number")
            let comparison = Comparison(left: left, right: right, relationship: relationship)
            let result = try words.checkFeatures(rule, on: "dog", in: sample, comparison: comparison)
            XCTAssertEqual(result.outcome, expected)
            XCTAssertEqual(result.requirement.outcome, .fits)
        }
    }

    func testComparisonRejectsRepeatedEndpointButKeepsDistinctRoles() throws {
        let words = try possession()
        let dog = selected("dog", form: "dog")
        let sample = try reading(words: [dog, selected("cat", form: "cat-sg")])
        let rule = Rule(id: "dog-number", require: "possessed-number", allowedValues: ["pl"])
        let owner = WordStructure.FeatureEndpoint(wordID: "dog", category: "possessor-number")
        let relationships: [Comparison.Relationship] = [.differentGroups, .sameGroup, .unknown]
        relationships.forEach { relationship in
            let repeated = Comparison(left: owner, right: owner, relationship: relationship)
            assertInvalid(["comparison", "right"]) { try words.checkFeatures(rule, on: "dog", in: sample, comparison: repeated) }
        }

        let dogNumber = WordStructure.FeatureEndpoint(wordID: "dog", category: "possessed-number")
        let distinct = Comparison(left: owner, right: dogNumber, relationship: .differentGroups, pairs: [.init(left: "pl", right: "sg")])
        let result = try words.checkFeatures(rule, on: "dog", in: sample, comparison: distinct)
        XCTAssertEqual(result.outcome, .notApplicable)
        XCTAssertEqual(result.comparison?.left.value, .specified("pl"))
        XCTAssertEqual(result.comparison?.right.value, .specified("sg"))

        let wrongDog = selected("dog", form: "dog", features: features(["possessor-number": "sg"]))
        let invalid = try reading(words: [wrongDog])
        let repeated = Comparison(left: owner, right: owner, relationship: .differentGroups)
        assertInvalid(["words", "0", "features", "possessor-number", "value"]) {
            try words.checkFeatures(rule, on: "dog", in: invalid, comparison: repeated)
        }
    }

    func testComparisonRequiresExplicitRelationshipsAndKeepsReadingsIndependent() throws {
        let words = try possession()
        let rule = Rule(id: "dog-number", require: "possessed-number", allowedValues: ["sg"])
        let left = WordStructure.FeatureEndpoint(wordID: "dog", category: "possessor-number")
        let right = WordStructure.FeatureEndpoint(wordID: "cat", category: "possessor-number")
        let dog = selected("dog", form: "dog", features: ["possessor-number": .init(value: .unknown)])
        let bothPlural = try reading("shared", words: [dog, selected("cat", form: "cat-pl")])
        let differentValues = try reading("alternative", words: [dog, selected("cat", form: "cat-sg")])
        let cases: [(Comparison.Relationship, Outcome, Outcome)] = [
            (.sameGroup, .fits, .conflicts),
            (.differentGroups, .notApplicable, .notApplicable),
            (.unknown, .insufficientInformation, .insufficientInformation)
        ]
        try cases.forEach { relationship, equal, unequal in
            let comparison = Comparison(left: left, right: right, relationship: relationship)
            let matching = try words.checkFeatures(rule, on: "dog", in: bothPlural, comparison: comparison)
            let distinct = try words.checkFeatures(rule, on: "dog", in: differentValues, comparison: comparison)

            XCTAssertEqual(matching.outcome, equal)
            XCTAssertEqual(distinct.outcome, unequal)
            XCTAssertEqual(distinct.readingID, "alternative")
            XCTAssertEqual(distinct.requirement.evidence.value, .specified("sg"))
            XCTAssertEqual(matching.comparison?.left.value, .specified("pl"))
            XCTAssertEqual(matching.comparison?.left.occurrence.feature?.value, .unknown)
            XCTAssertEqual(matching.comparison?.right.value, .specified("pl"))
            XCTAssertNil(matching.comparison?.right.occurrence.feature)
            XCTAssertEqual(distinct.comparison?.right.value, .specified("sg"))
        }
        let dogOnly = try words.checkFeatures(rule, on: "dog", in: differentValues)
        XCTAssertEqual(dogOnly.outcome, .fits)
        XCTAssertNil(dogOnly.comparison)
    }

    func testComparisonSeparatesMissingUnknownAndInapplicableWithoutCopyingValues() throws {
        let words = try possession()
        let dog = selected("dog", form: "dog")
        let comparison = Comparison(left: .init(wordID: "dog", category: "possessor-number"),
                                    right: .init(wordID: "cat", category: "possessor-number"), relationship: .sameGroup)
        let cases: [(Feature?, Outcome)] = [(nil, .insufficientInformation),
                                            (.init(value: .unknown), .insufficientInformation),
                                            (.init(value: .inapplicable), .conflicts)]
        try cases.forEach { feature, expected in
            let cat = Word.withFeatures(id: "cat", features: feature.map { ["possessor-number": $0] } ?? [:])
            let result = try words.checkFeatures(.init(id: "dog", require: "possessed-number"), on: "dog",
                                                 in: reading(words: [dog, cat]), comparison: comparison)
            XCTAssertEqual(result.outcome, expected)
            XCTAssertEqual(result.comparison?.left.value, .specified("pl"))
            XCTAssertEqual(result.comparison?.right.occurrence.feature, feature)
            XCTAssertEqual(result.comparison?.right.value, feature?.value)
        }
    }

    func testDocumentedExtensionAndUnlinkedLocalValueUseSameQuery() throws {
        let namespace = "cavinena-example"
        let category = GrammaticalCatalog.CategoryKey(namespace: namespace, id: "associated-motion")
        let before = GrammaticalCatalog.ValueKey(category: category, namespace: namespace, id: "go-before")
        let evidence = GrammaticalCatalog.Evidence(
            key: .init(namespace: namespace, id: "cavinena"), source: "Guillaume and Koch, 2021",
            language: "Cavineña", claim: "The two motion markers order going before or after seeing.", locator: "p. 4, example 1"
        )
        let catalog = try GrammaticalCatalog.builtIn.adding([
            .init(namespace: namespace, categories: [
                .init(key: category, definition: "Motion associated with an event.", evidence: [evidence.key])
            ], values: [.init(key: before, definition: "Motion before the event.", evidence: [evidence.key])], evidence: [evidence])
        ])
        let grammar = try Grammar.withCatalog(languageID: "test", categories: ["motion": ["before", "after"]],
                                              morphemes: [.init(id: "stem")], catalog: catalog, selections: [
            .init(localID: "motion", shared: category, values: [.init(localID: "before", shared: before)])
        ])
        let words = try WordStructure(grammar: grammar, entries: [])
        try ["before", "after"].forEach { local in
            let word = Word.withFeatures(id: "verb", features: features(["motion": local]))
            let result = try words.checkFeatures(.init(id: "motion", require: "motion"), on: "verb", in: reading(words: [word]))
            XCTAssertEqual(result.outcome, .fits)
            XCTAssertEqual(result.requirement.evidence.value, .specified(local))
        }
    }

    func testEnglishAndHmongNjuaHaveNoClusivityRequirement() throws {
        let number = GrammaticalCatalog.CategoryKey.builtIn("number")
        let many = Grammar.ValueSelection(localID: "many", shared: number.builtInValue("plural"))
        let two = Grammar.ValueSelection(localID: "two", shared: number.builtInValue("dual"))
        let englishGrammar = try Grammar.withCatalog(languageID: "english", categories: ["pronoun-number": ["many"]],
                                                     morphemes: [.init(id: "stem")], catalog: .builtIn, selections: [
            .init(localID: "pronoun-number", shared: number, values: [many])
        ])
        let hmongGrammar = try Grammar.withCatalog(languageID: "hmong-njua", categories: ["pronoun-number": ["two", "many"]],
                                                   morphemes: [.init(id: "stem")], catalog: .builtIn, selections: [
            .init(localID: "pronoun-number", shared: number, values: [two, many])
        ])
        let rule = Rule(id: "pronoun-number", require: "pronoun-number")
        let english = try WordStructure(grammar: englishGrammar, entries: [
            .init(id: "pronouns", senses: [], forms: [.init(id: "we", features: features(["pronoun-number": "many"]))])
        ])
        let hmongNjua = try WordStructure(grammar: hmongGrammar, entries: [
            .init(id: "pronouns", senses: [], forms: [
                .init(id: "wb", features: features(["pronoun-number": "two"])),
                .init(id: "peb", features: features(["pronoun-number": "many"]))
            ])
        ])
        try [(english, "we", "many"), (hmongNjua, "wb", "two"), (hmongNjua, "peb", "many")].forEach { words, form, value in
            let sample = try reading(languageID: words.grammar.languageID, words: [selected("pronoun", form: form)])
            let result = try words.checkFeatures(rule, on: "pronoun", in: sample)
            XCTAssertEqual(result.outcome, .fits)
            XCTAssertEqual(result.requirement.evidence.value, .specified(value))
            XCTAssertNil(words.grammar.categories["listener-inclusion"])
        }
        let contradiction = selected("pronoun", form: "peb", features: features(["pronoun-number": "two"]))
        let invalid = try reading(languageID: hmongGrammar.languageID, words: [contradiction])
        assertInvalid(["words", "0", "features", "pronoun-number", "value"]) {
            try hmongNjua.checkFeatures(rule, on: "pronoun", in: invalid)
        }
    }

    func testExplicitDifferentKeyPairsAreDirectionalAndExhaustive() throws {
        let words = try possession()
        let dog = selected("dog", form: "dog")
        let cat = Word.withFeatures(id: "cat", features: features(["owner-count": "many"]))
        let sample = try reading(words: [dog, cat])
        let rule = Rule(id: "dog", require: "possessed-number")
        let left = WordStructure.FeatureEndpoint(wordID: "dog", category: "possessor-number")
        let right = WordStructure.FeatureEndpoint(wordID: "cat", category: "owner-count")
        let cases: [([WordStructure.FeaturePair], Outcome)] = [
            ([.init(left: "pl", right: "many")], .fits),
            ([.init(left: "sg", right: "one")], .conflicts),
            ([], .conflicts)
        ]
        try cases.forEach { pairs, expected in
            let comparison = Comparison(left: left, right: right, relationship: .sameGroup, pairs: pairs)
            let result = try words.checkFeatures(rule, on: "dog", in: sample, comparison: comparison)
            XCTAssertEqual(result.outcome, expected)
            XCTAssertEqual(result.comparison?.comparison.pairs, pairs)
        }
        let reversed = Comparison(left: right, right: left, relationship: .sameGroup, pairs: [.init(left: "many", right: "pl")])
        XCTAssertEqual(try words.checkFeatures(rule, on: "dog", in: sample, comparison: reversed).outcome, .fits)
    }

    func testFormAndOccurrenceEvidenceKeepTheirOriginalExpressionLinksAndPaths() throws {
        let grammar = try Grammar(languageID: "test", categories: [
            "number": ["pl"], "person": ["first"], "kind": ["group"], "animacy": ["animate"]
        ],
                                  morphemes: [.init(id: "stem")])
        let stored: [String: Feature] = ["number": .init(value: .specified("pl"), realization: .morpheme("form-stem")),
                                         "person": .init(value: .specified("first"), realization: .zero),
                                         "kind": .init(value: .specified("group")), "animacy": .init(value: .unknown)]
        let form = WordForm(id: "form", features: stored, morphemes: [.init(id: "form-stem", morphemeID: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [.init(id: "pronouns", senses: [], forms: [form])])
        let supplied: [String: Feature] = ["number": .init(value: .specified("pl"), realization: .morpheme("word-occurrence")),
                                           "person": .init(value: .unknown), "animacy": .init(value: .specified("animate"))]
        let sample = try reading(words: [selected("word", form: "form", features: supplied)])
        let number = try words.checkFeatures(.init(id: "number", require: "number"), on: "word", in: sample).requirement.evidence
        XCTAssertEqual(number.form?.feature, stored["number"])
        XCTAssertEqual(number.form?.path, ["entries", "0", "forms", "0", "features", "number"])
        XCTAssertEqual(number.occurrence.feature, supplied["number"])
        XCTAssertEqual(number.occurrence.path, ["words", "0", "features", "number"])
        let person = try words.checkFeatures(.init(id: "person", require: "person"), on: "word", in: sample).requirement.evidence
        XCTAssertEqual(person.value, .specified("first"))
        XCTAssertEqual(person.form?.feature?.realization, .zero)
        XCTAssertEqual(person.occurrence.feature?.value, .unknown)
        let kind = try words.checkFeatures(.init(id: "kind", require: "kind"), on: "word", in: sample)
        XCTAssertEqual(kind.outcome, .fits)
        XCTAssertEqual(kind.requirement.evidence.form?.feature?.realization, .unasserted)
        XCTAssertNil(kind.requirement.evidence.occurrence.feature)
        let animacy = try words.checkFeatures(.init(id: "animacy", require: "animacy"), on: "word", in: sample)
        XCTAssertEqual(animacy.outcome, .fits)
        XCTAssertEqual(animacy.requirement.evidence.value, .specified("animate"))
        XCTAssertEqual(animacy.requirement.evidence.form?.feature?.value, .unknown)
    }

    func testLavukaleveFormsSupplyDistinctNumberAndListenerFeatures() throws {
        let words = try lavukaleve()
        let rows = [("el", "two", "excluded"), ("mel", "two", "included"), ("e", "many", "excluded"), ("me", "many", "included")]
        try rows.forEach { form, number, listener in
            let sample = try reading(words: [selected("pronoun", form: form)])
            let result = try words.checkFeatures(listenerRule(), on: "pronoun", in: sample)
            XCTAssertEqual(result.outcome, .fits)
            XCTAssertEqual(result.ruleID, "first-person-group")
            XCTAssertEqual(result.wordID, "pronoun")
            XCTAssertEqual(result.conditions.map { $0.evidence.value }, [.specified("first"), .specified(number)])
            XCTAssertEqual(result.requirement.evidence.form?.feature?.value, .specified(listener))
            XCTAssertNil(result.requirement.evidence.occurrence.feature)
            let inclusive = try words.checkFeatures(listenerRule(allowed: ["included"]), on: "pronoun", in: sample)
            XCTAssertEqual(inclusive.outcome, listener == "included" ? .fits : .conflicts)
        }
    }

    func testMalformedRulesAndComparisonsNameAuthoredFields() throws {
        let words = try possession()
        let sample = try reading(words: [selected("dog", form: "dog"), selected("cat", form: "cat-pl")])
        let rule = Rule(id: "dog", require: "possessed-number")
        let rules: [(Rule, [String])] = [
            (.init(id: "", require: "possessed-number"), ["rule", "id"]),
            (.init(id: "bad", require: "unknown"), ["rule", "require"]),
            (.init(id: "bad", require: "possessed-number", allowedValues: []), ["rule", "allowedValues"]),
            (.init(id: "bad", require: "possessed-number", allowedValues: ["trial"]), ["rule", "allowedValues", "trial"]),
            (.init(id: "bad", when: ["possessor-number": []], require: "possessed-number"), ["rule", "when", "possessor-number"]),
            (.init(id: "bad", when: ["possessor-number": ["two"]], require: "possessed-number"), ["rule", "when", "possessor-number", "two"]),
            (.init(id: "bad", when: ["missing": ["sg"]], require: "possessed-number"), ["rule", "when", "missing"])
        ]
        rules.forEach { invalid, path in assertInvalid(path) { try words.checkFeatures(invalid, on: "dog", in: sample) } }
        assertInvalid(["wordID"]) { try words.checkFeatures(rule, on: "other", in: sample) }

        let left = WordStructure.FeatureEndpoint(wordID: "dog", category: "possessor-number")
        let same = WordStructure.FeatureEndpoint(wordID: "cat", category: "possessor-number")
        let different = WordStructure.FeatureEndpoint(wordID: "cat", category: "owner-count")
        let comparisons: [(Comparison, [String])] = [
            (.init(left: left, right: different, relationship: .unknown), ["pairs"]),
            (.init(left: left, right: same, relationship: .sameGroup, pairs: []), ["pairs"]),
            (.init(left: left, right: .init(wordID: "missing", category: "possessor-number"), relationship: .sameGroup), ["right", "wordID"]),
            (.init(left: left, right: .init(wordID: "cat", category: "missing"), relationship: .differentGroups), ["right", "category"]),
            (.init(left: left, right: different, relationship: .sameGroup, pairs: [.init(left: "bad", right: "one")]), ["pairs", "0", "left"]),
            (.init(left: left, right: different, relationship: .sameGroup, pairs: [.init(left: "sg", right: "bad")]), ["pairs", "0", "right"])
        ]
        comparisons.forEach { invalid, path in
            assertInvalid(["comparison"] + path) { try words.checkFeatures(rule, on: "dog", in: sample, comparison: invalid) }
        }
    }

    func testReadingValidationWinsOverScopeAndQueryErrors() throws {
        let lavukaleve = try lavukaleve()
        let wrongListener = selected("pronoun", form: "mel", features: features(["listener-inclusion": "excluded"]))
        let noRule = Rule(id: "", require: "missing")
        let wrong = try reading(words: [wrongListener])
        assertInvalid(["words", "0", "features", "listener-inclusion", "value"]) {
            try lavukaleve.checkFeatures(noRule, on: "unknown", in: wrong)
        }
        let wrongOwner = selected("pronoun", form: "unknown")
        let broken = try reading(words: [wrongOwner])
        assertInvalid(["words", "0", "lexicalReference", "formID"]) {
            try lavukaleve.checkFeatures(listenerRule(), on: "pronoun", in: broken)
        }

        let words = try possession()
        let wrongDog = selected("dog", form: "dog", features: features(["possessor-number": "sg"]))
        let contrary = try reading(words: [wrongDog, selected("cat", form: "cat-sg")])
        assertInvalid(["words", "0", "features", "possessor-number", "value"]) {
            try words.checkFeatures(.init(id: "dog", require: "possessed-number"), on: "dog", in: contrary)
        }

        let grammar = try Grammar(languageID: "test", categories: ["number": ["two"]],
                                  morphemes: [.withLicensedBundles(id: "stem", licensedBundles: [["number": "two"]])])
        let licensed = try WordStructure(grammar: grammar, entries: [])
        let incomplete = try reading(words: [.init(id: "pronoun")])
        var originalError: Grammar.ValidationError?
        XCTAssertThrowsError(try licensed.validate(incomplete)) { originalError = $0 as? Grammar.ValidationError }
        XCTAssertNotNil(originalError)
        XCTAssertThrowsError(try licensed.checkFeatures(noRule, on: "pronoun", in: incomplete)) { queried in
            XCTAssertEqual(queried as? Grammar.ValidationError, originalError)
        }
        let complete = try reading(words: [.withFeatures(id: "pronoun", features: [
            "number": .init(value: .specified("two"), realization: .morpheme("pronoun-occurrence"))
        ])])
        XCTAssertEqual(try licensed.checkFeatures(.init(id: "number", require: "number"), on: "pronoun", in: complete).outcome, .fits)
    }

    func testUnlinkedEvidenceAndFailedScopeStayDistinct() throws {
        let words = try lavukaleve()
        let first = features(["person": "first", "pronoun-number": "two"])
        let cases: [(Feature?, Outcome)] = [(nil, .insufficientInformation),
                                            (.init(value: .unknown), .insufficientInformation),
                                            (.init(value: .inapplicable), .conflicts)]
        try cases.forEach { feature, expected in
            var supplied = first
            supplied["listener-inclusion"] = feature
            let word = Word.withLexicalReference(id: "pronoun", reference: .init(entryID: "pronouns"), features: supplied)
            let result = try words.checkFeatures(listenerRule(), on: "pronoun", in: reading(words: [word]))
            XCTAssertEqual(result.outcome, expected)
            XCTAssertEqual(result.requirement.evidence.occurrence.feature, feature)
            XCTAssertNil(result.requirement.evidence.form)
        }
        let scopes: [([String: Feature], Outcome, [Outcome])] = [
            (["person": .init(value: .unknown), "pronoun-number": .init(value: .specified("two"))],
             .insufficientInformation, [.insufficientInformation, .fits]),
            (["person": .init(value: .specified("third")), "pronoun-number": .init(value: .unknown)],
             .notApplicable, [.notApplicable, .insufficientInformation]),
            (["person": .init(value: .unknown), "pronoun-number": .init(value: .specified("one"))],
             .notApplicable, [.insufficientInformation, .notApplicable]),
            (["person": .init(value: .inapplicable), "pronoun-number": .init(value: .unknown)],
             .notApplicable, [.notApplicable, .insufficientInformation])
        ]
        try scopes.forEach { supplied, expected, outcomes in
            let word = Word.withFeatures(id: "pronoun", features: supplied)
            let result = try words.checkFeatures(listenerRule(), on: "pronoun", in: reading(words: [word]))
            XCTAssertEqual(result.outcome, expected)
            XCTAssertEqual(result.conditions.map(\.outcome), outcomes)
        }
    }
}

private extension WordFeatureCheckTests {
    typealias Comparison = WordStructure.FeatureComparison
    typealias Feature = PreparedGrammaticalReading.Feature
    typealias Outcome = WordStructure.FeatureCheck.Outcome
    typealias Rule = WordStructure.FeatureRule
    typealias Word = PreparedGrammaticalReading.Word

    func assertInvalid(_ path: [String], file: StaticString = #filePath, line: UInt = #line, _ check: () throws -> WordStructure.FeatureCheck) {
        XCTAssertThrowsError(try check(), file: file, line: line) {
            XCTAssertEqual(($0 as? Grammar.ValidationError)?.path, path, file: file, line: line)
        }
    }

    func features(_ values: [String: String]) -> [String: Feature] {
        values.mapValues { .init(value: .specified($0)) }
    }

    func lavukaleve() throws -> WordStructure {
        let grammar = try Grammar(languageID: "test", categories: [
            "person": ["first", "third"], "pronoun-number": ["one", "two", "many"], "listener-inclusion": ["included", "excluded"]
        ], morphemes: [.init(id: "stem")])
        let forms = [("el", "two", "excluded"), ("mel", "two", "included"), ("e", "many", "excluded"), ("me", "many", "included")].map {
            WordForm(id: $0.0, features: features(["person": "first", "pronoun-number": $0.1, "listener-inclusion": $0.2]))
        }
        return try WordStructure(grammar: grammar, entries: [.init(id: "pronouns", senses: [], forms: forms)])
    }

    func listenerRule(allowed: Set<String>? = nil) -> Rule {
        .init(id: "first-person-group", when: ["person": ["first"], "pronoun-number": ["two", "many"]],
              require: "listener-inclusion", allowedValues: allowed)
    }

    func possession() throws -> WordStructure {
        let number = GrammaticalCatalog.CategoryKey.builtIn("number")
        let local: [Grammar.ValueSelection] = [
            .init(localID: "sg", shared: number.builtInValue("singular")),
            .init(localID: "pl", shared: number.builtInValue("plural"))
        ]
        let grammar = try Grammar.withCatalog(languageID: "test", categories: [
            "possessed-number": ["sg", "pl"], "possessor-number": ["sg", "pl"], "owner-count": ["one", "many"]
        ], morphemes: [.init(id: "stem")], catalog: .builtIn, selections: [
            .init(localID: "possessed-number", shared: number, role: "possessed", scope: "possession", values: local),
            .init(localID: "possessor-number", shared: number, role: "possessor", scope: "possession", values: local)
        ])
        return try WordStructure(grammar: grammar, entries: [.init(id: "pronouns", senses: [], forms: [
            .init(id: "dog", features: features(["possessed-number": "sg", "possessor-number": "pl"])),
            .init(id: "cat-pl", features: features(["possessed-number": "sg", "possessor-number": "pl"])),
            .init(id: "cat-sg", features: features(["possessed-number": "sg", "possessor-number": "sg"]))
        ])])
    }

    func reading(_ id: String = "reading", languageID: String = "test", words: [Word]) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "phrase", forms: words.map { _ in "spoken" },
                                           boundaries: words.dropFirst().map { _ in .word })
        let occurrences = words.enumerated().map { index, word in
            PreparedGrammaticalReading.MorphemeOccurrence(id: "\(word.id)-occurrence", morphemeID: "stem",
                                                          grammaticalWordID: word.id, spans: [.init(wordIndex: index, segments: 0..<1)])
        }
        return .init(id: id, languageID: languageID, phrase: phrase, words: words, morphemes: occurrences)
    }

    func selected(_ id: String, form: String, features: [String: Feature] = [:]) -> Word {
        .withLexicalReference(id: id, reference: .init(entryID: "pronouns", formID: form), features: features)
    }
}
