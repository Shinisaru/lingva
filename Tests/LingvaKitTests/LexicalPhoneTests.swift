import Foundation
import LingvaKit
import XCTest

final class LexicalPhoneTests: XCTestCase {
    func testPhoneOnlyRealizationChecksExplicitMorasOnExceptionalInputs() throws {
        let form = try PhonologicalForm(id: "short", syllables: [Syllable(nucleus: ["a"], stress: .primary)],
                                        phoneExceptions: [0: .init(phonemeID: "a", phone: Phone("ɑ"))])
        let rule = try SequenceRule(id: "transfer", pattern: [.id("a")], output: [
            .init(material: .input(0), placement: .input(0), moras: .specified([.input(segment: 0, mora: 1)]))
        ])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")],
                                      moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: []), sequenceRules: [rule])
        XCTAssertThrowsError(try phonology.realize(form: form)) {
            XCTAssertEqual($0 as? SequenceMoraReferenceError, .init(inputIndex: 0, moraIndex: 1, outputIndex: 0))
        }
    }

    func testPhoneOnlyRealizationReturnsSavedExceptionWithPartialMoraCounts() throws {
        let form = try PhonologicalForm(id: "exception", syllables: [Syllable(nucleus: ["i"], stress: .primary)],
                                        phoneExceptions: [0: .init(phonemeID: "i", phone: Phone("ɪ"))])
        let phonology = try Phonology(phonemeRules: ["i": [.init(conditions: [], output: Phone("i"))]],
                                      phonemes: ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i")],
                                      moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: []))
        let language = try Language(id: "partial", name: "Partial counts", phonologicalForms: [form.id: form], phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let restored = try Language.load(from: url)
        let stored = try XCTUnwrap(restored.phonologicalForms[form.id])
        let expected = [SyllableRealization(coda: [], nucleus: [.realized(Phone("ɪ"))], onset: [])]
        XCTAssertEqual(try restored.realize(formID: stored.id), expected)
        XCTAssertEqual(try restored.phonology.realize(form: stored), expected)
        XCTAssertEqual(try restored.phonology.realize(phonologicalWord: stored.syllables)[0].nucleus, [.realized(Phone("i"))])
        XCTAssertThrowsError(try restored.trace(formID: stored.id)) {
            XCTAssertEqual($0 as? ProsodyError, .missingMoraCount(phonemeID: "i", syllableIndex: 0, position: 0))
        }
        XCTAssertThrowsError(try restored.realize(formID: "absent")) {
            XCTAssertEqual($0 as? Language.UnknownFormError, .init(formID: "absent"))
        }
    }

    func testFormIDSelectsTheExceptionalOccurrenceAfterReopening() throws {
        let language = try syntheticLanguage()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let bytes = try Data(contentsOf: url)
        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? Object)
        XCTAssertEqual(document["schemaVersion"] as? Int, 14)
        let restored = try Language.load(from: url)
        XCTAssertEqual(restored, language)
        try restored.save(to: url)
        XCTAssertEqual(try Data(contentsOf: url), bytes)

        let plain = try restored.trace(formID: "entryOne")
        let exception = try restored.trace(formID: "entry_one")
        XCTAssertEqual(plain.syllables[0].nucleus, [.realized(Phone("a")), .realized(Phone("a"))])
        XCTAssertEqual(exception.syllables[0].nucleus, [.realized(Phone("a")), .realized(Phone("ɑ"))])
        XCTAssertEqual(plain.alignment, exception.alignment)
        let word = try XCTUnwrap(restored.phonologicalForms["entry_one"]).syllables
        XCTAssertEqual(try restored.phonology.realize(phonologicalWord: word), plain.syllables)
        XCTAssertThrowsError(try restored.trace(formID: "absent")) {
            XCTAssertEqual($0 as? Language.UnknownFormError, .init(formID: "absent"))
        }
    }

    func testFormExceptionNarrowsTheLicensedVariantsOnlyForItsOwnOccurrence() throws {
        let baseline = try syntheticLanguage()
        let variation = try AllophonicVariation(conditions: [.atWordEdge(.end)], outputs: [Phone("a"), Phone("ɑ")])
        let phonology = try Phonology(
            elsewherePhones: ["a": Phone("a")], phonemes: baseline.phonology.phonemes, variationRules: ["a": [variation]]
        )
        let language = try Language(id: baseline.id, name: baseline.name, phonologicalForms: baseline.phonologicalForms, phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let restored = try Language.load(from: url)
        XCTAssertEqual(try restored.trace(formID: "entryOne").syllables[0].nucleus, [.realized(Phone("a")), .variants([Phone("a"), Phone("ɑ")])])
        XCTAssertEqual(try restored.trace(formID: "entry_one").syllables[0].nucleus, [.realized(Phone("a")), .realized(Phone("ɑ"))])
    }

    func testExceptionsFollowReusedMaterialThroughReorderingAndSplitting() throws {
        let form = try PhonologicalForm(id: "entry", syllables: [Syllable(nucleus: ["a", "a", "a"], stress: .primary)],
                                        phoneExceptions: [0: .init(phonemeID: "a", phone: Phone("ə")),
                                                          1: .init(phonemeID: "a", phone: Phone("ɑ")),
                                                          2: .init(phonemeID: "a", phone: Phone("æ"))])
        let rule = try SequenceRule(id: "remap", pattern: [.id("a"), .id("a"), .id("a")], output: [
            .init(material: .input(1), placement: .input(0), moras: .specified([])),
            .init(material: .phone(Phone("e"), sources: [0]), placement: .input(0), moras: .specified([])),
            .init(material: .input(1), placement: .input(0), moras: .specified([]))
        ])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")], sequenceRules: [rule])
        let result = try phonology.trace(form: form)
        XCTAssertEqual(result.alignment.outputSources, [[1], [0], [1]])
        XCTAssertEqual(result.alignment.inputOutputs, [[1], [0, 2], []])
        XCTAssertEqual(result.syllables[0].nucleus, [.realized(Phone("ɑ")), .realized(Phone("e")), .realized(Phone("ɑ"))])
        XCTAssertEqual(try phonology.realize(form: form), result.syllables)
    }

    func testLexicalPhonePreservesStagedChangesAndDonorEvidence() throws {
        let makeNasal = AllophonicRule.FeatureChange(conditions: [], stageID: "nasalize", operation: .set(.nasality(.nasal)))
        let copy = AllophonicRule.FeatureChange(conditions: [], stageID: "copy", operation: .copy(.nasality, from: .init(direction: .next, domain: .sameSyllable)))
        let a = Phoneme(id: "a", kind: .vowel(.init(initialQuality: .init(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))),
                        phonation: .modal, nasality: .oral, quantity: .short)
        let i = Phoneme(id: "i", kind: .vowel(.init(initialQuality: .init(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked))),
                        phonation: .modal, nasality: .oral, quantity: .short)
        let phonology = try Phonology(
            phonemes: [a.id: a, i.id: i],
            surfaceProfiles: ["a": SurfaceProfile(rules: [copy]), "i": SurfaceProfile(rules: [makeNasal])],
            processStages: [.init(id: "nasalize", input: .underlying), .init(id: "copy", input: .previousStage)]
        )
        let form = try PhonologicalForm(id: "staged", syllables: [Syllable(nucleus: ["a", "i"], stress: .primary)],
                                        phoneExceptions: [1: .init(phonemeID: "i", phone: Phone("z"))])
        let general = try phonology.trace(phonologicalWord: form.syllables)
        let result = try phonology.trace(form: form)
        XCTAssertEqual(result.guaranteedChanges, [.init(rule: makeNasal, targetIndex: 1, triggerIndex: nil, donorIndex: nil),
                                                   .init(rule: copy, targetIndex: 0, triggerIndex: nil, donorIndex: 1)])
        XCTAssertEqual(result.guaranteedChanges, general.guaranteedChanges)
        XCTAssertEqual(try phonology.realize(form: form), result.syllables)
        XCTAssertEqual(general.syllables[0].nucleus, [.realized(Phone("ã")), .realized(Phone("ĩ"))])
        XCTAssertEqual(result.syllables[0].nucleus, [general.syllables[0].nucleus[0], .realized(Phone("z"))])
        XCTAssertEqual(result.prosody?.stresses, [.primary])

        let bad = try PhonologicalForm(id: "no-donor", syllables: [Syllable(nucleus: ["a"], stress: .primary)],
                                      phoneExceptions: [0: .init(phonemeID: "a", phone: Phone("z"))])
        XCTAssertThrowsError(try phonology.trace(form: bad)) { XCTAssertTrue($0 is SurfaceRealizationError) }
    }

    func testDirectCodingPreservesCollidingFormIDsAndReportsInvalidOccurrencePaths() throws {
        let language = try syntheticLanguage()
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertEqual(try decoder.decode(Language.self, from: encoder.encode(language)), language)

        let value = try XCTUnwrap(language.phonologicalForms["entry_one"])
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? Object)
        let valid = try XCTUnwrap((object["phoneExceptions"] as? [Object])?.first)
        let mutations: [(rows: [Object], row: Int, field: String)] = [
            ([valid, valid], 1, "inputIndex"),
            ([valid.merging(["inputIndex": -1]) { $1 }], 0, "inputIndex"),
            ([valid.merging(["inputIndex": 2]) { $1 }], 0, "inputIndex"),
            ([valid.merging(["phoneme": "wrong"]) { $1 }], 0, "phoneme"),
            ([valid.merging(["unused": true]) { $1 }], 0, "unused")
        ]
        try mutations.forEach { mutation in
            let bytes = try JSONSerialization.data(withJSONObject: object.merging(["phoneExceptions": mutation.rows]) { $1 })
            XCTAssertThrowsError(try JSONDecoder().decode(PhonologicalForm.self, from: bytes)) { error in
                guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("Expected a located exception error, got \(error)") }
                XCTAssertEqual(context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }, ["phoneExceptions", String(mutation.row), mutation.field])
                XCTAssertEqual(context.codingPath.map(\.intValue), [nil, mutation.row, nil])
            }
        }
        XCTAssertThrowsError(try PhonologicalForm(id: "f", syllables: value.syllables, phoneExceptions: [1: .init(phonemeID: "b", phone: Phone("b"))])) {
            switch $0 as? LanguageConfigurationError {
            case let .invalidField(_, path, _): XCTAssertEqual(path, ["phonologicalForms", "f", "phoneExceptions", "0", "phoneme"])
            default: XCTFail("Expected a located phoneme mismatch, got \($0)")
            }
        }
    }

    func testBareLanguageRequiresVersionFourteenFieldsTogether() throws {
        let language = try syntheticLanguage()
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(language)) as? Object)
        var forms = try XCTUnwrap(original["phonologicalForms"] as? [String: Object])
        forms["entryOne"]?.removeValue(forKey: "phoneExceptions")
        let missingRow = try JSONSerialization.data(withJSONObject: original.merging(["phonologicalForms": forms]) { $1 })
        XCTAssertThrowsError(try JSONDecoder().decode(Language.self, from: missingRow)) { error in
            guard case let DecodingError.keyNotFound(key, context) = error else { return XCTFail("Expected a missing field, got \(error)") }
            XCTAssertEqual(key.stringValue, "phoneExceptions")
            XCTAssertEqual(context.codingPath.map(\.stringValue), ["phonologicalForms", "entryOne"])
        }

        var phonology = try XCTUnwrap(original["phonology"] as? Object)
        phonology.removeValue(forKey: "variationRules")
        let missingRules = try JSONSerialization.data(withJSONObject: original.merging(["phonology": phonology]) { $1 })
        XCTAssertThrowsError(try JSONDecoder().decode(Language.self, from: missingRules)) { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("Expected a schema mismatch, got \(error)") }
            XCTAssertEqual(context.codingPath.last?.stringValue, "phoneExceptions")
        }
    }

    func testSchemaRequiresAnExceptionListOnEveryFormAndRejectsItInOlderFiles() throws {
        let language = try syntheticLanguage()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
        func check(version: Int, remove: Bool, expected: String) throws {
            var document = original
            document["schemaVersion"] = version
            var data = try XCTUnwrap(document["data"] as? Object)
            var phonology = try XCTUnwrap(data["phonology"] as? Object)
            var forms = try XCTUnwrap(data["phonologicalForms"] as? [String: Object])
            if version < 14 { phonology.removeValue(forKey: "variationRules") }
            if remove { forms["entryOne"]?.removeValue(forKey: "phoneExceptions") }
            else { forms.removeValue(forKey: "entryOne") }
            data["phonology"] = phonology
            data["phonologicalForms"] = forms
            document["data"] = data
            try JSONSerialization.data(withJSONObject: document).write(to: url)
            XCTAssertThrowsError(try Language.load(from: url)) { error in
                switch error as? LanguageConfigurationError {
                case let .invalidField(id, path, _):
                    XCTAssertEqual(id, "synthetic")
                    XCTAssertEqual(path, ["data", "phonologicalForms", expected, "phoneExceptions"])
                default: XCTFail("Expected a located configuration error, got \(error)")
                }
            }
        }
        try check(version: 14, remove: true, expected: "entryOne")
        try check(version: 13, remove: false, expected: "entry_one")
    }
}

private extension LexicalPhoneTests {
    typealias Object = [String: Any]

    func syntheticLanguage() throws -> Language {
        let word = try [Syllable(nucleus: ["a", "a"], stress: .primary)]
        let plain = try PhonologicalForm(id: "entryOne", syllables: word)
        let exceptional = try PhonologicalForm(id: "entry_one", syllables: word, phoneExceptions: [1: .init(phonemeID: "a", phone: Phone("ɑ"))])
        let phonology = try Phonology(phonemeRules: ["a": [.init(conditions: [], output: Phone("a"))]], phonemes: ["a": PhonemeFixture.vowel(id: "a")])
        return try Language(id: "synthetic", name: "Synthetic homophones", phonologicalForms: [plain.id: plain, exceptional.id: exceptional], phonology: phonology)
    }
}
