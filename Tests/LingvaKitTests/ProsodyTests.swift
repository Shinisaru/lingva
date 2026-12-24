import LingvaKit
import XCTest

final class ProsodyTests: XCTestCase {
    func testHopiRegularPrimaryStressOnSuppliedParses() throws {
        // WALS ch. 16 §2.4: hoˈnani, ˈsipmasmi, ˈnaatɪhota.
        // Gordon and van der Hulst, Word Stress, §5.3.6: disyllabic ˈko.ho.
        let profile = try hopiProfile()
        let examples: [(PhonologicalWord, [Syllable.Stress])] = try [
            ([syllable("h", "o"), syllable("n", "a"), syllable("n", "i")], [.unstressed, .primary, .unstressed]),
            ([syllable("s", "i", "p"), syllable("m", "a", "s"), syllable("m", "i")], [.primary, .unstressed, .unstressed]),
            ([syllable("n", "aa"), syllable("t", "ɪ"), syllable("h", "o"), syllable("t", "a")],
             [.primary, .unstressed, .unstressed, .unstressed]),
            ([syllable("k", "o"), syllable("h", "o")], [.primary, .unstressed]),
            ([syllable("h", "o")], [.primary])
        ]
        try examples.forEach { word, expected in
            let assigned = try profile.assigningStress(to: word, lexicalStress: .preserve)
            XCTAssertEqual(assigned.map(\.stress), expected)
            XCTAssertEqual(assigned.map(\.onset), word.map(\.onset))
            XCTAssertEqual(assigned.map(\.nucleus), word.map(\.nucleus))
            XCTAssertEqual(assigned.map(\.coda), word.map(\.coda))
            XCTAssertTrue(word.allSatisfy { $0.stress == .unannotated })
        }

        let closed = examples[1].0
        let longOnly = try hopiProfile(criterion: .longVowel)
        XCTAssertEqual(try longOnly.weight(of: closed[0]), .light)
        XCTAssertEqual(try longOnly.assigningStress(to: closed, lexicalStress: .preserve).map(\.stress), [.unstressed, .primary, .unstressed])
        let finalAllowed = try hopiProfile(allowFinal: true)
        XCTAssertEqual(try finalAllowed.assigningStress(to: examples[3].0, lexicalStress: .preserve).map(\.stress), [.unstressed, .primary])
    }

    func testMorasIdentifyRepeatedNucleusAndCodaOccurrences() throws {
        let analysis = MoraicAnalysis(nucleusMoras: ["aa": .two, "a": .one, "n": .one], moraicCodas: ["p"])
        let profile = try Phonology(phonemes: inventory, syllablePatterns: [:], moraicAnalysis: analysis)
        let complex = try Syllable(coda: ["p", "n", "p"], nucleus: ["aa", "a"], onset: ["p"], stress: .unannotated)
        let word = try [syllable("h", "o"), complex]
        let moras = try profile.moras(in: word, at: 1)
        XCTAssertEqual(moras.map(\.address), (0..<5).map { MoraAddress(syllableIndex: 1, moraIndex: $0) })
        XCTAssertEqual(moras.map(\.constituent), [.nucleus, .nucleus, .nucleus, .coda, .coda])
        XCTAssertEqual(moras.map(\.position), [0, 0, 1, 0, 2])
        let syllabicN = try Syllable(nucleus: ["n"], stress: .unannotated)
        XCTAssertEqual(try profile.moras(in: [syllabicN], at: 0).count, 1)
        XCTAssertThrowsError(try profile.moras(in: word, at: 0)) {
            XCTAssertEqual($0 as? ProsodyError, .missingMoraCount(phonemeID: "o", syllableIndex: 0, position: 0))
        }
        XCTAssertThrowsError(try profile.moras(in: word, at: 2)) {
            XCTAssertEqual($0 as? ProsodyError, .syllableIndexOutOfRange(2))
        }
    }

    func testOperationsRequireTheirDeclaredProfilesAndValidateTheWholeWord() throws {
        let profile = try Phonology(phonemes: inventory)
        let first = try syllable("h", "o")
        XCTAssertThrowsError(try profile.weight(of: first)) { XCTAssertEqual($0 as? ProsodyError, .missingWeightCriterion) }
        XCTAssertThrowsError(try profile.moras(in: [first], at: 0)) { XCTAssertEqual($0 as? ProsodyError, .missingMoraicAnalysis) }
        XCTAssertThrowsError(try profile.assigningStress(to: [first], lexicalStress: .replace)) {
            XCTAssertEqual($0 as? ProsodyError, .missingPrimaryStressRule)
        }
        let missing = try Syllable(nucleus: ["unknown"], stress: .unannotated)
        XCTAssertThrowsError(try profile.moras(in: [first, missing], at: 0)) {
            XCTAssertEqual($0 as? PhonotacticError, .init(syllableIndex: 1, constituent: .nucleus, position: 0, reason: .unknownPhoneme("unknown")))
        }
    }

    func testPoliciesPreserveLexicalOverridesOrReplaceThemExplicitly() throws {
        let profile = try hopiProfile()
        let word = try [syllable("h", "o", stress: .unstressed), syllable("n", "a", stress: .secondary), syllable("n", "i", stress: .primary)]
        XCTAssertEqual(try profile.assigningStress(to: word, lexicalStress: .preserve), word)
        XCTAssertEqual(try profile.assigningStress(to: word, lexicalStress: .replace).map(\.stress), [.unstressed, .primary, .unstressed])
        let first = try syllable("h", "o", stress: .primary)
        XCTAssertThrowsError(try profile.assigningStress(to: [first] + Array(word.dropFirst()), lexicalStress: .preserve)) {
            XCTAssertEqual($0 as? ProsodyError, .multiplePrimaryStresses(first: 0, second: 2))
        }
        let unknown = try syllable("n", "i")
        try [Syllable.Stress.secondary, .unstressed].forEach { stress in
            let locked = try syllable("h", "o", stress: stress)
            XCTAssertThrowsError(try profile.assigningStress(to: [unknown, locked, unknown], lexicalStress: .preserve)) {
                XCTAssertEqual($0 as? ProsodyError, .conflictingLexicalStress(syllableIndex: 1, stress: stress))
            }
        }
        let secondary = try syllable("h", "o", stress: .secondary)
        XCTAssertEqual(try profile.assigningStress(to: [secondary, unknown, unknown], lexicalStress: .preserve).map(\.stress),
                       [.secondary, .primary, .unstressed])
    }

    func testWeightUsesVowelQuantityAndTheDeclaredCodaCriterion() throws {
        let profile = try hopiProfile()
        XCTAssertEqual(try profile.weight(of: syllable("h", "unspecified", "p")), .heavy)
        XCTAssertThrowsError(try profile.weight(of: syllable("h", "unspecified"))) {
            XCTAssertEqual($0 as? ProsodyError, .indeterminateVowelQuantity(phonemeID: "unspecified", syllableIndex: 0, position: 0))
        }
        let first = try syllable("h", "unspecified")
        let committed = try syllable("n", "i", stress: .primary)
        XCTAssertEqual(try profile.assigningStress(to: [first, first, committed], lexicalStress: .preserve).map(\.stress),
                       [.unstressed, .unstressed, .primary])
        try [(["unspecified", "aa"], Syllable.Weight.heavy), (["a", "a"], .light), (["n"], .light)].forEach { ids, weight in
            let parsed = try Syllable(nucleus: ids, stress: .unannotated)
            XCTAssertEqual(try profile.weight(of: parsed), weight)
        }
    }
}

private extension ProsodyTests {
    func hopiProfile(criterion: SyllableWeightCriterion = .longVowelOrCoda, allowFinal: Bool = false) throws -> Phonology {
        try Phonology(phonemes: inventory, syllablePatterns: [:], primaryStressRule: .initialIfHeavyOtherwiseSecond(allowFinal: allowFinal),
                      weightCriterion: criterion)
    }

    var inventory: [Phoneme.ID: Phoneme] {
        let vowels: [(String, Vowel.Height, Vowel.Backness, Vowel.LipRounding, Phoneme.SegmentalQuantity)] = [
            ("i", .close, .front, .unrounded, .short), ("ɪ", .nearClose, .nearFront, .unrounded, .short),
            ("a", .open, .central, .unrounded, .short), ("aa", .open, .central, .unrounded, .long),
            ("o", .closeMid, .back, .rounded, .short), ("unspecified", .open, .central, .unrounded, .unmarked)
        ]
        let consonants: [(String, Consonant.MannerOfArticulation, Consonant.PlaceOfArticulation, Phoneme.Nasality)] = [
            ("h", .fricative, .glottal, .oral), ("k", .stop, .velar, .oral), ("m", .stop, .bilabial, .nasal),
            ("n", .stop, .alveolar, .nasal), ("p", .stop, .bilabial, .oral), ("s", .fricative, .alveolar, .oral),
            ("t", .stop, .alveolar, .oral)
        ]
        let members = vowels.map { id, height, backness, rounding, quantity in
            let vowel = Vowel(initialQuality: .init(height: height, backness: backness, rounding: rounding, tongueRoot: .unmarked))
            return Phoneme(id: id, kind: .vowel(vowel), phonation: .modal, nasality: .oral, quantity: quantity)
        } + consonants.map { id, manner, place, nasality in
            let consonant = Consonant(manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unspecified)
            return Phoneme(id: id, kind: .consonant(consonant), phonation: nasality == .nasal ? .modal : .voiceless, nasality: nasality, quantity: .unmarked)
        }
        return Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) })
    }

    func syllable(_ onset: String, _ nucleus: String, _ coda: String? = nil, stress: Syllable.Stress = .unannotated) throws -> Syllable {
        try Syllable(coda: coda.map { [$0] } ?? [], nucleus: [nucleus], onset: [onset], stress: stress)
    }
}
