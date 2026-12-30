import Foundation
import LingvaKit
import XCTest

final class SpellingCoverageBaselineTests: XCTestCase {
    func testConfigurationRejectsDamagedKneeSegmentationAtItsAuthoredField() throws {
        let entry = try speechLinkedEntry()
        try withSavedConfiguration(entry) { url in
            let saved = try Data(contentsOf: url)
            let cases: [(unitIDs: [String], field: [String], reason: String)] = [
                (["k", "n", "e", "missing"], ["unitIDs", "3"], "unknown written unit"),
                (["n", "k", "e", "e"], ["text"], "text disagrees with its supplied written units")
            ]
            try cases.forEach { unitIDs, field, reason in
                try replaceKneeUnits(with: unitIDs, in: saved).write(to: url)
                XCTAssertThrowsError(try LanguageConfiguration.load(from: url)) { error in
                    XCTAssertEqual(error as? LanguageConfigurationError, .invalidField(
                        languageID: entry.language.id,
                        path: ["data", "description", "writing", "systems", "0", "spellings", "2"] + field,
                        reason: reason
                    ))
                }
            }
        }
    }

    func testReadLookupsDistinguishReadingOnlyFromExplicitSpeechLinks() throws {
        let language = try language(forms: [
            ("read-base", ["r"], ["iː"], ["d"]),
            ("read-past", ["r"], ["ɛ"], ["d"])
        ])
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "read-stem")])
        let words = try WordStructure(grammar: grammar, entries: [])
        let readings = try ["base", "past"].map { use in
            let phrase = try PhonologicalPhrase(id: "read-\(use)-phrase", forms: ["read-\(use)"], boundaries: [])
            return PreparedGrammaticalReading(id: "use-\(use)", languageID: language.id, phrase: phrase,
                                              words: [.init(id: "verb")], morphemes: [
                .init(id: "stem", morphemeID: "read-stem", grammaticalWordID: "verb",
                      spans: [.init(wordIndex: 0, segments: 0..<3)])
            ])
        }
        let system = WritingSystem(id: "latin", units: units(["r", "ea", "d"]), spellings: [
            .init(id: "read", text: "read", unitIDs: ["r", "ea", "d"])
        ])
        let base = WritingDescription.Link(id: "base", systemID: system.id, spellingID: "read",
                                           spokenFormIDs: ["read-base"], grammaticalReadingID: "use-base")
        let past = WritingDescription.Link(id: "past", systemID: system.id, spellingID: "read",
                                           grammaticalReadingID: "use-past")
        let writing = try WritingDescription(language: language, words: words, systems: [system],
                                             readings: readings, links: [base, past])
        let description = try LanguageDescription(language: language, words: words, readings: readings, writing: writing)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)

        try withSavedConfiguration(entry) { url in
            let reopened = try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first?.description)
            let writing = try XCTUnwrap(reopened.writing)
            XCTAssertEqual(writing.spellings(matching: "read", in: system.id), system.spellings)
            XCTAssertEqual(writing.links(for: "read", in: system.id), [base, past])
            XCTAssertEqual(writing.links(toReadingID: "use-past"), [past])
            let pastReading = try XCTUnwrap(writing.readings.first { $0.id == "use-past" })
            XCTAssertEqual(pastReading.phrase.forms, ["read-past"])
            XCTAssertEqual(writing.links(toSpokenForms: pastReading.phrase.forms), [])
            XCTAssertEqual(writing.links(toSpokenForms: ["read-base"]), [base])
            XCTAssertEqual(writing.readings, reopened.readings)
        }

        let conflictingPast = WritingDescription.Link(id: past.id, systemID: system.id, spellingID: past.spellingID,
                                                      spokenFormIDs: ["read-base"], grammaticalReadingID: "use-past")
        XCTAssertThrowsError(try WritingDescription(language: language, words: words, systems: [system],
                                                   readings: readings, links: [base, conflictingPast])) { error in
            XCTAssertEqual(error as? WritingDescription.ValidationError, .init(
                path: ["links", "1", "spokenFormIDs"], reason: "spoken form sequence disagrees with the linked reading"
            ))
        }
    }

    func testSpellingUnitsAndWholeSpokenLinksReopenIndependently() throws {
        let entry = try speechLinkedEntry()
        try withSavedConfiguration(entry) { url in
            let reopened = try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first)
            XCTAssertEqual(reopened, entry)
            let writing = try XCTUnwrap(reopened.description?.writing)

            let ship = writing.spellings(matching: "ship", in: "latin")
            XCTAssertEqual(ship.map(\.id), ["ship-digraph", "ship-letters"])
            XCTAssertEqual(ship.map(\.unitIDs), [["sh", "i", "p"], ["s", "h", "i", "p"]])
            XCTAssertEqual(writing.links(toSpokenForms: ["ship"]).map(\.spellingID), ship.map(\.id))

            let knee = try XCTUnwrap(writing.spellings(matching: "knee", in: "latin").first)
            XCTAssertEqual(knee.unitIDs, ["k", "n", "e", "e"])
            XCTAssertEqual(writing.links(for: knee.id, in: "latin").map(\.spokenFormIDs), [["knee"]])
            XCTAssertEqual(reopened.language.phonologicalForms.mapValues { form in
                form.syllables.flatMap { $0.onset + $0.nucleus + $0.coda }
            }, ["gray": ["ɡ", "r", "eɪ"], "knee": ["n", "iː"], "ship": ["ʃ", "ɪ", "p"]])

            let variants = writing.links(toSpokenForms: ["gray"])
            XCTAssertEqual(variants.map(\.spellingID), ["gray", "grey"])
            XCTAssertEqual(writing.spellings(matching: "gray", in: "latin").map(\.id), ["gray"])
            XCTAssertEqual(writing.spellings(matching: "grey", in: "latin").map(\.id), ["grey"])
        }
    }

    func testWritingOnlyConfigurationReopensWithoutSpeechFormsOrReadings() throws {
        let language = try language(forms: [])
        let system = WritingSystem(id: "latin", units: units(["k", "n", "e"]), spellings: [
            .init(id: "knee", text: "knee", unitIDs: ["k", "n", "e", "e"])
        ])
        let writing = try WritingDescription(language: language, systems: [system])
        let description = try LanguageDescription(language: language, writing: writing)
        let entry = try LanguageConfiguration.Entry(language: language, description: description)
        try withSavedConfiguration(entry) { url in
            let reopened = try XCTUnwrap(LanguageConfiguration.load(from: url).entries.first)
            XCTAssertTrue(reopened.language.phonologicalForms.isEmpty)
            let description = try XCTUnwrap(reopened.description)
            XCTAssertNil(description.words)
            XCTAssertTrue(description.readings.isEmpty)
            let writing = try XCTUnwrap(description.writing)
            XCTAssertEqual(writing.spellings(matching: "knee", in: system.id), system.spellings)
            XCTAssertEqual(writing.links(for: "knee", in: system.id), [])
        }
    }
}

private extension SpellingCoverageBaselineTests {
    func language(forms: [(id: String, onset: [String], nucleus: [String], coda: [String])]) throws -> Language {
        // These controls use segment IDs for broad pronunciations. The shared fixtures supply placeholder features.
        let consonants = Set(forms.flatMap { $0.onset + $0.coda }).map(PhonemeFixture.consonant(id:))
        let vowels = Set(forms.flatMap(\.nucleus) + ["iː"]).map(PhonemeFixture.vowel(id:))
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: (consonants + vowels).map { ($0.id, $0) }))
        let spoken = try forms.map { id, onset, nucleus, coda in
            try PhonologicalForm(id: id, syllables: [.init(coda: coda, nucleus: nucleus, onset: onset, stress: .primary)])
        }
        return try Language(id: "spelling-controls", name: "English spelling controls",
                            phonologicalForms: Dictionary(uniqueKeysWithValues: spoken.map { ($0.id, $0) }),
                            phonology: phonology)
    }

    func replaceKneeUnits(with unitIDs: [String], in saved: Data) throws -> Data {
        var file = try XCTUnwrap(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        var entry = try XCTUnwrap(file["data"] as? [String: Any])
        var description = try XCTUnwrap(entry["description"] as? [String: Any])
        var writing = try XCTUnwrap(description["writing"] as? [String: Any])
        var systems = try XCTUnwrap(writing["systems"] as? [[String: Any]])
        let systemIndex = try XCTUnwrap(systems.firstIndex { $0["id"] as? String == "latin" })
        var spellings = try XCTUnwrap(systems[systemIndex]["spellings"] as? [[String: Any]])
        let spellingIndex = try XCTUnwrap(spellings.firstIndex { $0["id"] as? String == "knee" })
        spellings[spellingIndex]["unitIDs"] = unitIDs
        systems[systemIndex]["spellings"] = spellings
        writing["systems"] = systems
        description["writing"] = writing
        entry["description"] = description
        file["data"] = entry
        return try JSONSerialization.data(withJSONObject: file)
    }

    func speechLinkedEntry() throws -> LanguageConfiguration.Entry {
        let language = try language(forms: [
            ("ship", ["ʃ"], ["ɪ"], ["p"]),
            ("knee", ["n"], ["iː"], []),
            ("gray", ["ɡ", "r"], ["eɪ"], [])
        ])
        let system = WritingSystem(id: "latin", units: units(["s", "h", "sh", "i", "p", "k", "n", "e"]), spellings: [
            .init(id: "ship-digraph", text: "ship", unitIDs: ["sh", "i", "p"]),
            .init(id: "ship-letters", text: "ship", unitIDs: ["s", "h", "i", "p"]),
            .init(id: "knee", text: "knee", unitIDs: ["k", "n", "e", "e"]),
            .init(id: "gray", text: "gray"),
            .init(id: "grey", text: "grey")
        ])
        let targets = ["ship", "ship", "knee", "gray", "gray"]
        let links = zip(system.spellings, targets).map { spelling, target in
            WritingDescription.Link(id: "\(spelling.id)-spoken", systemID: system.id, spellingID: spelling.id, spokenFormIDs: [target])
        }
        let writing = try WritingDescription(language: language, systems: [system], links: links)
        let description = try LanguageDescription(language: language, writing: writing)
        return try LanguageConfiguration.Entry(language: language, description: description)
    }

    func units(_ texts: [String]) -> [WritingSystem.Unit] {
        texts.map { .init(id: $0, text: $0) }
    }

    func withSavedConfiguration(_ entry: LanguageConfiguration.Entry, check: (URL) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("json")
        defer { try? FileManager.default.removeItem(at: url) }
        try LanguageConfiguration(entries: [entry]).save(to: url)
        try check(url)
    }
}
