import LingvaKit
import XCTest

final class GrammaticalCatalogInventoryTests: XCTestCase {
    // Approved C01b pairs extracted from the core, nominal and verbal research tables.
    private static let approvedInventory = """
        adjective-inflection strong weak
        anaphor-type reciprocal reflexive
        animacy animate human inanimate nonhuman
        aspect habitual imperfective iterative perfect perfective progressive prospective
        case abessive ablative absolutive accusative adessive allative benefactive causal-final comitative
        case comparative considerative dative delative distributive elative equative ergative essive genitive
        case illative inessive instrumental lative locative nominative partitive perlative subelative subessive
        case sublative superessive superlative temporal terminative translative vocative
        clause-type declarative exclamative imperative interrogative
        clusivity exclusive inclusive
        definiteness definite indefinite
        degree absolute-superlative comparative equative positive superlative
        deictic-anchor addressee both speaker
        deictic-distance distal medial proximal
        deictic-elevation higher level lower
        direction direct inverse
        evidentiality auditory direct indirect inferential nonvisual-sensory reportative visual
        gender common feminine masculine neuter
        group-composition additive associative
        honorific-marking elevating formal humble informal
        logophoricity logophoric plain
        mirativity mirative
        mood conditional desiderative imperative indicative jussive necessitative optative potential purposive
        mood quotative subjunctive
        nominal-state absolute construct
        number augmented count-plural dual general greater-paucal greater-plural minimal paucal plural singular
        number trial unit-augmented
        obviation obviative proximate
        person first second third
        polarity negative positive
        reality-status irrealis realis
        relative-time sequential simultaneous
        specificity nonspecific specific
        switch-reference different-subject same-subject
        tense future nonfuture nonpast past pluperfect present recent-past remote-past
        transitivity intransitive transitive
        valency-change applicative causative
        verb-form converb finite gerundive infinitive participle supine verbal-noun
        voice active antipassive middle passive reciprocal reflexive
        """

    func testBuiltInMatchesApprovedInventory() {
        let catalog = GrammaticalCatalog.builtIn
        let rows = Self.approvedInventory.split(separator: "\n").map { line in
            line.split(separator: " ").map(String.init)
        }
        let categories = Set(rows.map { GrammaticalCatalog.CategoryKey.builtIn($0[0]) })
        let values = rows.flatMap { row in
            let category = GrammaticalCatalog.CategoryKey.builtIn(row[0])
            return row.dropFirst().map { category.builtInValue($0) }
        }

        XCTAssertEqual(categories.count, 34)
        XCTAssertEqual(values.count, 160)
        XCTAssertEqual(Set(values).count, 160)
        XCTAssertEqual(Set(catalog.categories.keys), categories)
        XCTAssertEqual(Set(catalog.values.keys), Set(values))
        XCTAssertEqual(GrammaticalCatalog(), catalog)
    }

    func testBuiltInPreservesRepeatedValueIDsUnderTheirCategories() throws {
        let catalog = GrammaticalCatalog.builtIn
        let collisions = [
            ("case", "degree", "comparative"),
            ("direction", "evidentiality", "direct"),
            ("case", "degree", "equative"),
            ("clause-type", "mood", "imperative"),
            ("degree", "polarity", "positive"),
            ("anaphor-type", "voice", "reciprocal"),
            ("anaphor-type", "voice", "reflexive"),
            ("case", "degree", "superlative")
        ]
        try collisions.forEach { first, second, id in
            let leftKey = GrammaticalCatalog.ValueKey(
                category: .builtIn(first), namespace: GrammaticalCatalog.builtInNamespace, id: id
            )
            let left = try XCTUnwrap(catalog.values[leftKey])
            let right = try XCTUnwrap(catalog.values[GrammaticalCatalog.CategoryKey.builtIn(second).builtInValue(id)])
            XCTAssertEqual(left.key.id, right.key.id)
            XCTAssertNotEqual(left.key, right.key)
            XCTAssertNotEqual(left.definition, right.definition)
        }
        XCTAssertNil(catalog.values[GrammaticalCatalog.CategoryKey.builtIn("tense").builtInValue("dual")])
    }

    func testBuiltInProvidesInspectableEvidenceForEveryDefinition() {
        let catalog = GrammaticalCatalog.builtIn
        let definitions = catalog.categories.values.map { ($0.definition, $0.evidence) } +
            catalog.values.values.map { ($0.definition, $0.evidence) }
        definitions.forEach { definition, links in
            XCTAssertFalse(definition.allSatisfy(\.isWhitespace))
            XCTAssertFalse(links.isEmpty)
            XCTAssertTrue(links.allSatisfy { catalog.evidence[$0] != nil })
        }
        catalog.evidence.forEach { key, source in
            XCTAssertEqual(key, source.key)
            XCTAssertEqual(key.namespace, GrammaticalCatalog.builtInNamespace)
            XCTAssertFalse(source.claim.allSatisfy(\.isWhitespace))
            XCTAssertFalse(source.language.allSatisfy(\.isWhitespace))
            XCTAssertFalse(source.source.allSatisfy(\.isWhitespace))
        }
    }

    func testDirectionLinksEachPlainsCreeHelpingExampleToItsSource() throws {
        let catalog = GrammaticalCatalog.builtIn
        let direction = GrammaticalCatalog.CategoryKey.builtIn("direction")
        let cases = [
            ("direct", "UD Voice, Dir, Plains Cree example", "Niwīcihānānak", "-ā-"),
            ("inverse", "UD Voice, Inv, Plains Cree example", "Niwīcihikonānak", "-iko-")
        ]
        try cases.forEach { id, locator, form, marker in
            let value = try XCTUnwrap(catalog.values[direction.builtInValue(id)])
            let sources = value.evidence.compactMap { catalog.evidence[$0] }
            let source = try XCTUnwrap(sources.first { $0.language == "Plains Cree" })

            XCTAssertEqual(source.source, "https://universaldependencies.org/u/feat/Voice.html", id)
            XCTAssertEqual(source.locator, locator, id)
            XCTAssertTrue(source.claim.contains(form), id)
            XCTAssertTrue(source.claim.contains(marker), id)
        }
    }

    func testGenderIncludesEvidenceForNumberedAgreementClasses() throws {
        let catalog = GrammaticalCatalog.builtIn
        let definition = try XCTUnwrap(catalog.categories[.builtIn("gender")])
        let evidence = definition.evidence.compactMap { catalog.evidence[$0] }

        XCTAssertTrue(evidence.contains { $0.language == "Russian" && $0.locator == "WALS 30, example 1" })
        XCTAssertTrue(evidence.contains { $0.language == "Swahili" && $0.source.hasSuffix("/NounClass.html") })
    }
}
