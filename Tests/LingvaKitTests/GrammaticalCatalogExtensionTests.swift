import LingvaKit
import XCTest

final class GrammaticalCatalogExtensionTests: XCTestCase {
    typealias Catalog = GrammaticalCatalog

    func testAssociatedMotionKeepsScopedValuesAndExactEvidence() throws {
        let namespace = "cavinena-example"
        let categoryKey = Catalog.CategoryKey(namespace: namespace, id: "associated-motion")
        let evidenceKey = Catalog.EvidenceKey(namespace: namespace, id: "guillaume-koch-example-1")
        let evidence = Catalog.Evidence(
            key: evidenceKey, source: "Guillaume and Koch, 2021", language: "Cavineña",
            claim: "ba-ti- places going before seeing and ba-kena- places going after seeing.",
            locator: "p. 4, example 1"
        )
        let category = Catalog.CategoryDefinition(
            key: categoryKey, definition: "Grammatical marking of motion relative to the verb's event.",
            evidence: [evidenceKey], label: "Associated motion"
        )
        let before = Catalog.ValueDefinition(
            key: .init(category: categoryKey, namespace: namespace, id: "go-before"),
            definition: "Going precedes the event.", evidence: [evidenceKey]
        )
        let after = Catalog.ValueDefinition(
            key: .init(category: categoryKey, namespace: namespace, id: "go-after"),
            definition: "Going follows the event.", evidence: [evidenceKey]
        )
        let baseline = Catalog.builtIn
        let catalog = try baseline.adding([
            .init(namespace: namespace, categories: [category], values: [before, after], evidence: [evidence])
        ])

        XCTAssertEqual(catalog.categories[categoryKey], category)
        XCTAssertEqual(catalog.values[before.key], before)
        XCTAssertEqual(catalog.values[after.key], after)
        XCTAssertEqual(catalog.values[before.key]?.evidence.compactMap { catalog.evidence[$0] }, [evidence])
        XCTAssertEqual(catalog.values[after.key]?.evidence.compactMap { catalog.evidence[$0] }, [evidence])
        XCTAssertNil(baseline.categories[categoryKey])
        XCTAssertNil(catalog.categories[.builtIn("associated-motion")])
        XCTAssertEqual(Catalog.builtIn, baseline)
    }

    func testBareValueIDsDoNotMakeCatalogReferencesInterchangeable() throws {
        let catalog = Catalog.builtIn
        let direction = Catalog.CategoryKey.builtIn("direction")
        let evidentiality = Catalog.CategoryKey.builtIn("evidentiality")
        let grammaticalCase = Catalog.CategoryKey.builtIn("case")
        let degree = Catalog.CategoryKey.builtIn("degree")
        let number = Catalog.CategoryKey.builtIn("number")
        let tense = Catalog.CategoryKey.builtIn("tense")
        let directDirection = try XCTUnwrap(catalog.values[direction.builtInValue("direct")])
        let directEvidence = try XCTUnwrap(catalog.values[evidentiality.builtInValue("direct")])
        let caseSuperlative = try XCTUnwrap(catalog.values[grammaticalCase.builtInValue("superlative")])
        let degreeSuperlative = try XCTUnwrap(catalog.values[degree.builtInValue("superlative")])

        XCTAssertNotEqual(directDirection.key, directEvidence.key)
        XCTAssertNotEqual(directDirection.definition, directEvidence.definition)
        XCTAssertNotEqual(caseSuperlative.key, degreeSuperlative.key)
        XCTAssertNotEqual(caseSuperlative.definition, degreeSuperlative.definition)
        XCTAssertNotNil(catalog.values[number.builtInValue("dual")])
        XCTAssertNil(catalog.values[tense.builtInValue("dual")])
    }

    func testBlankDefinitionAndEvidenceFieldsIdentifyTheAuthoredField() {
        let evidence = fixtureEvidence(namespace: "fixture")
        let category = Catalog.CategoryDefinition(
            key: .init(namespace: "fixture", id: "category"), definition: " \n\t ", evidence: [evidence.key]
        )
        assertInvalid(
            [.init(namespace: "fixture", categories: [category], values: [], evidence: [evidence])],
            at: ["extensions", "0", "categories", "0", "definition"]
        )

        let fields = [
            ("source", Catalog.Evidence(key: evidence.key, source: " ", language: evidence.language, claim: evidence.claim)),
            ("language", Catalog.Evidence(key: evidence.key, source: evidence.source, language: " ", claim: evidence.claim)),
            ("claim", Catalog.Evidence(key: evidence.key, source: evidence.source, language: evidence.language, claim: " "))
        ]
        fields.forEach { field, incomplete in
            assertInvalid(
                [.init(namespace: "fixture", categories: [], values: [], evidence: [incomplete])],
                at: ["extensions", "0", "evidence", "0", field]
            )
        }
    }

    func testCategoryNamespacesRemainPartOfValueIdentity() throws {
        let contributor = "value-author"
        let valueEvidence = fixtureEvidence(namespace: contributor)
        let categoryBundles = ["first", "second"].map { namespace in
            let evidence = fixtureEvidence(namespace: namespace)
            let category = Catalog.CategoryDefinition(
                key: .init(namespace: namespace, id: "shared-spelling"),
                definition: "A distinction from \(namespace).", evidence: [evidence.key]
            )
            return Catalog.Extension(namespace: namespace, categories: [category], values: [], evidence: [evidence])
        }
        let values = categoryBundles.flatMap(\.categories).map { category in
            Catalog.ValueDefinition(
                key: .init(category: category.key, namespace: contributor, id: "value"),
                definition: "A value in \(category.key.namespace).", evidence: [valueEvidence.key]
            )
        }
        let valueBundle = Catalog.Extension(
            namespace: contributor, categories: [], values: values, evidence: [valueEvidence]
        )
        let catalog = try Catalog.builtIn.adding([valueBundle] + categoryBundles)

        XCTAssertEqual(Set(values.map(\.key)).count, 2)
        values.forEach { value in
            XCTAssertNotNil(catalog.categories[value.key.category])
            XCTAssertEqual(catalog.values[value.key], value)
        }
    }

    func testContributorsCanReuseValueIDsInsideOneCategory() throws {
        let number = Catalog.CategoryKey.builtIn("number")
        let builtInDual = number.builtInValue("dual")
        let baseline = Catalog.builtIn
        let extensions = ["first", "second"].map { namespace in
            let evidence = fixtureEvidence(namespace: namespace)
            let value = Catalog.ValueDefinition(
                key: .init(category: number, namespace: namespace, id: "dual"),
                definition: "Synthetic contribution from \(namespace).", evidence: [evidence.key], label: "Dual"
            )
            return Catalog.Extension(namespace: namespace, categories: [], values: [value], evidence: [evidence])
        }
        let catalog = try baseline.adding(extensions)

        XCTAssertEqual(catalog, try baseline.adding(Array(extensions.reversed())))
        XCTAssertEqual(catalog.categories, baseline.categories)
        XCTAssertEqual(catalog.values.count, baseline.values.count + 2)
        XCTAssertEqual(catalog.values[builtInDual], baseline.values[builtInDual])
        try extensions.forEach { bundle in
            let value = try XCTUnwrap(bundle.values.first)
            XCTAssertEqual(catalog.values[value.key], value)
            XCTAssertNil(baseline.values[value.key])
        }
        let first = try XCTUnwrap(extensions.first)
        let secondKey = try XCTUnwrap(extensions.last?.values.first?.key)
        XCTAssertNil(try baseline.adding([first]).values[secondKey])
        XCTAssertEqual(Catalog.builtIn, baseline)
    }

    func testCrossContributionReferencesResolveInEitherOrder() throws {
        let categoryKey = Catalog.CategoryKey(namespace: "category-author", id: "category")
        let firstEvidence = fixtureEvidence(namespace: "category-author")
        let secondEvidence = fixtureEvidence(namespace: "value-author")
        let category = Catalog.CategoryDefinition(
            key: categoryKey, definition: "Category supplied by its defining namespace.",
            evidence: [secondEvidence.key]
        )
        let value = Catalog.ValueDefinition(
            key: .init(category: categoryKey, namespace: "value-author", id: "reading"),
            definition: "Value supplied by a separate contributor.", evidence: [firstEvidence.key]
        )
        let categoryBundle = Catalog.Extension(
            namespace: "category-author", categories: [category], values: [], evidence: [firstEvidence]
        )
        let valueBundle = Catalog.Extension(
            namespace: "value-author", categories: [], values: [value], evidence: [secondEvidence]
        )

        let catalog = try Catalog.builtIn.adding([valueBundle, categoryBundle])
        XCTAssertEqual(catalog, try Catalog.builtIn.adding([categoryBundle, valueBundle]))
        XCTAssertEqual(catalog.categories[categoryKey]?.evidence.compactMap { catalog.evidence[$0] }, [secondEvidence])
        XCTAssertEqual(catalog.values[value.key]?.evidence.compactMap { catalog.evidence[$0] }, [firstEvidence])
    }

    func testDuplicateFullKeysIdentifyLaterDeclarations() {
        let evidence = fixtureEvidence(namespace: "fixture")
        let category = Catalog.CategoryDefinition(
            key: .init(namespace: "fixture", id: "category"), definition: "A fixture distinction.", evidence: [evidence.key]
        )
        let value = Catalog.ValueDefinition(
            key: .init(category: category.key, namespace: "fixture", id: "value"),
            definition: "One fixture value.", evidence: [evidence.key]
        )
        let preceding = Catalog.Extension(
            namespace: "preceding", categories: [], values: [], evidence: [fixtureEvidence(namespace: "preceding")]
        )
        assertInvalid(
            [preceding, .init(namespace: "fixture", categories: [category, category], values: [value], evidence: [evidence])],
            at: ["extensions", "1", "categories", "1", "key"]
        )
        assertInvalid(
            [preceding, .init(namespace: "fixture", categories: [category], values: [value, value], evidence: [evidence])],
            at: ["extensions", "1", "values", "1", "key"]
        )
        assertInvalid(
            [preceding, .init(namespace: "fixture", categories: [category], values: [value], evidence: [evidence, evidence])],
            at: ["extensions", "1", "evidence", "1", "key"]
        )
    }

    func testFictionOnlyCitationRemainsInspectableForHumanReview() throws {
        let namespace = "fiction"
        let key = Catalog.CategoryKey(namespace: namespace, id: "moon-phase")
        let evidence = Catalog.Evidence(
            key: .init(namespace: namespace, id: "fictional-example"),
            source: "Invented grammar for the test fixture", language: "Fictional test variety",
            claim: "The fictional sketch assigns an inflection to the full moon."
        )
        let category = Catalog.CategoryDefinition(
            key: key, definition: "Distinguishes lunar phases in the fictional sketch.",
            evidence: [evidence.key]
        )
        let value = Catalog.ValueDefinition(
            key: .init(category: key, namespace: namespace, id: "full-moon"),
            definition: "The phase with a fully illuminated disk.", evidence: [evidence.key]
        )

        // This records provenance for review. The fictional source cannot establish R36 attestation.
        let catalog = try Catalog.builtIn.adding([
            .init(namespace: namespace, categories: [category], values: [value], evidence: [evidence])
        ])
        XCTAssertEqual(catalog.categories[key]?.evidence.compactMap { catalog.evidence[$0] }, [evidence])
        XCTAssertEqual(catalog.values[value.key], value)
    }

    func testMissingAndUnresolvedEvidenceIdentifyAuthoredReferences() {
        let available = fixtureEvidence(namespace: "fixture")
        let missing = Catalog.EvidenceKey(namespace: "absent", id: available.key.id)
        let key = Catalog.CategoryKey(namespace: "fixture", id: "category")
        let withoutEvidence = Catalog.CategoryDefinition(key: key, definition: "A fixture distinction.", evidence: [])
        let withUnresolvedEvidence = Catalog.ValueDefinition(
            key: .init(category: .builtIn("number"), namespace: "fixture", id: "value"),
            definition: "One fixture value.", evidence: [available.key, missing]
        )

        assertInvalid(
            [.init(namespace: "fixture", categories: [withoutEvidence], values: [], evidence: [available])],
            at: ["extensions", "0", "categories", "0", "evidence"]
        )
        assertInvalid(
            [.init(namespace: "fixture", categories: [], values: [withUnresolvedEvidence], evidence: [available])],
            at: ["extensions", "0", "values", "0", "evidence", "1"]
        )
    }

    func testNamespacesPreventBuiltInAndForeignContributions() {
        [Catalog.builtInNamespace, " \n "].forEach { namespace in
            assertInvalid(
                [.init(namespace: namespace, categories: [], values: [], evidence: [])],
                at: ["extensions", "0", "namespace"]
            )
        }
        let evidence = fixtureEvidence(namespace: "fixture")
        let foreign = Catalog.CategoryDefinition(
            key: .init(namespace: "another-author", id: "category"), definition: "A fixture distinction.",
            evidence: [evidence.key]
        )
        assertInvalid(
            [.init(namespace: "fixture", categories: [foreign], values: [], evidence: [evidence])],
            at: ["extensions", "0", "categories", "0", "key", "namespace"]
        )
        let foreignValue = Catalog.ValueDefinition(
            key: .init(category: .builtIn("number"), namespace: "another-author", id: "value"),
            definition: "One fixture value.", evidence: [evidence.key]
        )
        assertInvalid(
            [.init(namespace: "fixture", categories: [], values: [foreignValue], evidence: [evidence])],
            at: ["extensions", "0", "values", "0", "key", "namespace"]
        )
    }

    func testRealLanguageCitationCanStillBeIrrelevantToTheClaim() throws {
        let baseline = Catalog.builtIn
        let singular = try XCTUnwrap(baseline.values[Catalog.CategoryKey.builtIn("number").builtInValue("singular")])
        let key = Catalog.CategoryKey(namespace: "unsupported", id: "moon-phase")
        let category = Catalog.CategoryDefinition(
            key: key, definition: "A claimed grammatical category for the phase of the moon.", evidence: singular.evidence
        )
        let catalog = try baseline.adding([.init(namespace: key.namespace, categories: [category], values: [], evidence: [])])

        // The reference resolves. An attestation review must reject it for this claim.
        XCTAssertEqual(catalog.categories[key]?.evidence, singular.evidence)
        XCTAssertEqual(catalog.evidence, baseline.evidence)
    }

    func testUnknownCategoryCannotResolveToBuiltInCategoryOfTheSameName() {
        let evidence = fixtureEvidence(namespace: "fixture")
        let unknownNumber = Catalog.CategoryKey(namespace: "absent", id: "number")
        let value = Catalog.ValueDefinition(
            key: .init(category: unknownNumber, namespace: "fixture", id: "plural"),
            definition: "One fixture value.", evidence: [evidence.key]
        )

        assertInvalid(
            [.init(namespace: "fixture", categories: [], values: [value], evidence: [evidence])],
            at: ["extensions", "0", "values", "0", "key", "category"]
        )
    }
}

private extension GrammaticalCatalogExtensionTests {
    func assertInvalid(
        _ extensions: [Catalog.Extension], at path: [String],
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try Catalog.builtIn.adding(extensions), file: file, line: line) { error in
            guard let diagnostic = error as? Catalog.ValidationError else {
                return XCTFail("Expected a catalog validation error, received \(error)", file: file, line: line)
            }
            XCTAssertEqual(diagnostic.path, path, file: file, line: line)
            XCTAssertFalse(diagnostic.reason.isEmpty, file: file, line: line)
        }
    }

    func fixtureEvidence(namespace: String) -> Catalog.Evidence {
        .init(
            key: .init(namespace: namespace, id: "source"), source: "Synthetic evidence fixture",
            language: "Synthetic test variety", claim: "A claim for checking structural validation."
        )
    }
}
