import LingvaKit
import XCTest

final class GeneralStressTests: XCTestCase {
    func testFixedPenultimateStressOnSuppliedPolishWords() throws {
        // WALS chapter 14, table 2 documents the placement. These fixtures use regular words.
        let phonology = try Phonology(phonemes: inventory, primaryStressRule: .fixed(edge: .end, offset: 1))
        let words = [
            ("k ɔ t", [Syllable.Stress.primary]),
            ("v ɔ.d a", [.primary, .unstressed]),
            ("k ɔ.bʲ ɛ.t a", [.unstressed, .primary, .unstressed]),
            ("t ɛ.l ɛ.f ɔ.n ɨ", [.unstressed, .unstressed, .primary, .unstressed])
        ]
        try words.forEach { spelling, expected in
            let supplied = try parse(spelling)
            let assigned = try phonology.assigningStress(to: supplied, lexicalStress: .replace)
            XCTAssertEqual(assigned.map(\.stress), expected, spelling)
            XCTAssertEqual(assigned.map(\.onset), supplied.map(\.onset), spelling)
            XCTAssertEqual(assigned.map(\.nucleus), supplied.map(\.nucleus), spelling)
            XCTAssertEqual(assigned.map(\.coda), supplied.map(\.coda), spelling)
        }
    }

    func testFixedStressClampsToAvailableSyllablesFromEitherEdge() throws {
        let word = try parse("a.a.a")
        let start = try Phonology(phonemes: inventory, primaryStressRule: .fixed(edge: .start, offset: 1))
        let end = try Phonology(phonemes: inventory, primaryStressRule: .fixed(edge: .end, offset: 4))
        XCTAssertEqual(try start.assigningStress(to: word, lexicalStress: .replace).map(\.stress), [.unstressed, .primary, .unstressed])
        XCTAssertEqual(try end.assigningStress(to: word, lexicalStress: .replace).map(\.stress), [.primary, .unstressed, .unstressed])
    }

    func testIngaCodaWeightSelectsFinalOrPenultimateStress() throws {
        // WALS chapter 16, example (7). Rhotic, nasal, and glide codas contribute weight in this fixture.
        let rhotics = PhonemeClass(id: "rhotics", predicates: [.consonant(.manner(.tapOrFlap))])
        let weight = PrimaryStressRule.Weight.matchingCoda([
            .memberOf(rhotics.id), .feature(.nasality(.nasal)), .feature(.consonant(.manner(.approximant)))
        ])
        let phonology = try Phonology(phonemeClasses: [rhotics.id: rhotics], phonemes: inventory,
                                     primaryStressRule: .weightSensitive(edge: .end, window: 2, fallbackOffset: 1, weight: weight))
        let blood = try parse("j a.w a r")
        let seven = try parse("k a n.tʃ i s")
        let toBring = try parse("a.p a.m u j")
        let secondPersonPlural = try parse("k a m.k u.n a")
        XCTAssertEqual(try phonology.assigningStress(to: blood, lexicalStress: .replace).map(\.stress), [.unstressed, .primary])
        XCTAssertEqual(try phonology.assigningStress(to: seven, lexicalStress: .replace).map(\.stress), [.primary, .unstressed])
        XCTAssertEqual(try phonology.assigningStress(to: toBring, lexicalStress: .replace).map(\.stress), [.unstressed, .unstressed, .primary])
        XCTAssertEqual(try phonology.assigningStress(to: secondPersonPlural, lexicalStress: .replace).map(\.stress), [.unstressed, .primary, .unstressed])
        XCTAssertEqual(try phonology.weight(of: blood[1]), .heavy)
        XCTAssertEqual(try phonology.weight(of: seven[1]), .light)
        XCTAssertEqual(try phonology.weight(of: secondPersonPlural[0]), .heavy)
        XCTAssertEqual(try phonology.weight(of: parse("r a")[0]), .light)
        XCTAssertEqual(try phonology.weight(of: parse("? r")[0]), .heavy)
    }

    func testLexicalOverridesOfThePrimaryAndSecondaryPattern() throws {
        let phonology = try Phonology(phonemes: inventory, primaryStressRule: .fixed(edge: .end, offset: 1),
                                     alternatingSecondaryStress: true)
        let withheld = try syllable(nucleus: "a", stress: .unstressed)
        let secondary = try syllable(nucleus: "a", stress: .secondary)
        let primary = try syllable(nucleus: "a", stress: .primary)
        let open = try syllable(nucleus: "a")
        let word = [withheld, secondary, open, open, primary, open, open]
        let kept = try phonology.analyzingStress(in: word, lexicalStress: .preserve)
        XCTAssertEqual(kept.word.map(\.stress), [.unstressed, .secondary, .secondary, .unstressed, .primary, .unstressed, .unstressed])
        XCTAssertEqual(kept.feet.map(\.syllables), [0..<2, 2..<4, 4..<6])
        let replaced = try phonology.analyzingStress(in: word, lexicalStress: .replace)
        XCTAssertEqual(replaced.word.map(\.stress), [.unstressed, .secondary, .unstressed, .secondary, .unstressed, .primary, .unstressed])
        XCTAssertEqual(replaced.feet.map(\.syllables), [1..<3, 3..<5, 5..<7])
    }

    func testRepeatedInventoryVowelKeepsTheFallbackAtEitherEdge() throws {
        let word = try parse("a.a")
        let vowel = try XCTUnwrap(inventory["a"])
        let quantities: [Phoneme.SegmentalQuantity] = [.unmarked, .short, .long, .overlong]
        try [PrimaryStressRule.Edge.start, .end].forEach { edge in
            let expected: [Syllable.Stress] = edge == .start ? [.primary, .unstressed] : [.unstressed, .primary]
            try quantities.forEach { quantity in
                var vowels = inventory
                vowels["a"] = Phoneme(id: vowel.id, kind: vowel.kind, phonation: vowel.phonation, nasality: vowel.nasality, quantity: quantity)
                let phonology = try Phonology(
                    phonemes: vowels, primaryStressRule: .weightSensitive(edge: edge, window: 2, fallbackOffset: 0, weight: .longVowel)
                )
                XCTAssertEqual(try phonology.assigningStress(to: word, lexicalStress: .replace).map(\.stress), expected)
                XCTAssertEqual(try phonology.analyzingStress(in: word, lexicalStress: .replace).word.map(\.stress), expected)
                if quantity == .unmarked {
                    XCTAssertThrowsError(try phonology.weight(of: word[0])) {
                        XCTAssertEqual($0 as? ProsodyError, .indeterminateVowelQuantity(phonemeID: "a", syllableIndex: 0, position: 0))
                    }
                }
            }
        }
    }

    func testWaraoAlternatingSecondaryStressAndBinaryFeet() throws {
        // Kager, Appendix A.2. Test an unpaired initial syllable, and both even and odd foot patterns.
        let phonology = try Phonology(phonemes: inventory, primaryStressRule: .fixed(edge: .end, offset: 1),
                                     alternatingSecondaryStress: true)
        let examples: [(String, [Syllable.Stress], [Range<Int>])] = [
            ("k o.r a.n u", [.unstressed, .primary, .unstressed], [1..<3]),
            ("j i.w a.r a.n a.e", [.unstressed, .secondary, .unstressed, .primary, .unstressed], [1..<3, 3..<5]),
            ("j a.p u.r u.k i.t a.n e.h a.s e",
             [.secondary, .unstressed, .secondary, .unstressed, .secondary, .unstressed, .primary, .unstressed],
             [0..<2, 2..<4, 4..<6, 6..<8]),
            ("e.n a.h o.r o.a.h a.k u.t a.i",
             [.unstressed, .secondary, .unstressed, .secondary, .unstressed, .secondary, .unstressed, .primary, .unstressed],
             [1..<3, 3..<5, 5..<7, 7..<9])
        ]
        try examples.forEach { spelling, stresses, feet in
            let word = try parse(spelling)
            let analysis = try phonology.analyzingStress(in: word, lexicalStress: .preserve)
            XCTAssertEqual(analysis.word.map(\.stress), stresses, spelling)
            XCTAssertEqual(analysis.feet.map(\.syllables), feet, spelling)
            XCTAssertEqual(try phonology.assigningStress(to: word, lexicalStress: .preserve), analysis.word)
        }
        let stressed = try phonology.analyzingStress(in: parse("a"), lexicalStress: .preserve)
        XCTAssertEqual(stressed.word.map(\.stress), [.primary])
        XCTAssertTrue(stressed.feet.isEmpty)
    }

    func testWeightWindowKeepsIndependentUnmarkedVowelsUncertain() throws {
        let vowel = try XCTUnwrap(inventory["a"])
        var vowels = inventory
        vowels["a"] = Phoneme(id: vowel.id, kind: vowel.kind, phonation: vowel.phonation, nasality: vowel.nasality, quantity: .unmarked)
        let phonology = try Phonology(
            phonemes: vowels, primaryStressRule: .weightSensitive(edge: .start, window: 2, fallbackOffset: 0, weight: .longVowel)
        )
        let word = try parse("a.?")
        let expected = ProsodyError.indeterminateVowelQuantity(phonemeID: "a", syllableIndex: 0, position: 0)
        XCTAssertThrowsError(try phonology.assigningStress(to: word, lexicalStress: .replace)) {
            XCTAssertEqual($0 as? ProsodyError, expected)
        }
        XCTAssertThrowsError(try phonology.analyzingStress(in: word, lexicalStress: .replace)) {
            XCTAssertEqual($0 as? ProsodyError, expected)
        }

        let bothVowels = try Syllable(nucleus: ["a", "?"], stress: .unannotated)
        XCTAssertEqual(
            try phonology.assigningStress(to: [bothVowels, word[1]], lexicalStress: .replace).map(\.stress), [.primary, .unstressed]
        )
        XCTAssertThrowsError(try phonology.assigningStress(to: [word[0], bothVowels], lexicalStress: .replace)) {
            XCTAssertEqual($0 as? ProsodyError, expected)
        }
    }

    func testWeightWindowUsesOnlyRelevantWeightAndHonorsItsFallback() throws {
        let phonology = try Phonology(phonemes: inventory,
                                     primaryStressRule: .weightSensitive(edge: .start, window: 2, fallbackOffset: 1, weight: .longVowel))
        XCTAssertEqual(try phonology.assigningStress(to: parse("aː.?.?"), lexicalStress: .replace).map(\.stress),
                       [.primary, .unstressed, .unstressed])
        XCTAssertEqual(try phonology.assigningStress(to: parse("a.?.aː"), lexicalStress: .replace).map(\.stress),
                       [.unstressed, .primary, .unstressed])
        XCTAssertThrowsError(try phonology.assigningStress(to: parse("?.aː"), lexicalStress: .replace)) {
            XCTAssertEqual($0 as? ProsodyError, .indeterminateVowelQuantity(phonemeID: "?", syllableIndex: 0, position: 0))
        }
        let edgeFallback = try Phonology(phonemes: inventory,
                                         primaryStressRule: .weightSensitive(edge: .start, window: 2, fallbackOffset: 0, weight: .longVowel))
        XCTAssertEqual(try edgeFallback.assigningStress(to: parse("?.a"), lexicalStress: .replace).map(\.stress),
                       [.primary, .unstressed])
        XCTAssertThrowsError(try edgeFallback.assigningStress(to: parse("?.aː"), lexicalStress: .replace)) {
            XCTAssertEqual($0 as? ProsodyError, .indeterminateVowelQuantity(phonemeID: "?", syllableIndex: 0, position: 0))
        }
    }
}

private extension GeneralStressTests {
    var inventory: [Phoneme.ID: Phoneme] {
        let vowelIDs = ["a", "aː", "e", "ɛ", "i", "o", "ɔ", "u", "ɨ", "?"]
        let quality = Vowel.Quality(height: .open, backness: .central, rounding: .unrounded, tongueRoot: .unmarked)
        let vowels = vowelIDs.map { id in
            Phoneme(id: id, kind: .vowel(Vowel(initialQuality: quality)), phonation: .modal, nasality: .oral,
                    quantity: id == "?" ? .unmarked : id == "aː" ? .long : .short)
        }
        let consonantIDs = ["bʲ", "d", "f", "h", "j", "k", "l", "m", "n", "p", "r", "s", "t", "tʃ", "v", "w"]
        let manners: [String: Consonant.MannerOfArticulation] = ["j": .approximant, "r": .tapOrFlap, "w": .approximant]
        let consonants = consonantIDs.map { id in
            let consonant = Consonant(manner: manners[id] ?? .stop, primaryPlace: .alveolar,
                                      airstream: .pulmonicEgressive, aspiration: .unaspirated)
            let nasality: Phoneme.Nasality = ["m", "n"].contains(id) ? .nasal : .oral
            return Phoneme(id: id, kind: .consonant(consonant), phonation: .modal, nasality: nasality, quantity: .unmarked)
        }
        return Dictionary(uniqueKeysWithValues: (vowels + consonants).map { ($0.id, $0) })
    }

    /// The fixtures give syllable boundaries and inventory IDs. Each listed syllable has exactly one vowel.
    func parse(_ transcription: String) throws -> PhonologicalWord {
        let members = inventory
        return try transcription.split(separator: ".").map { part in
            let ids = part.split(separator: " ").map(String.init)
            let nucleus = try XCTUnwrap(ids.firstIndex { id in
                switch members[id]?.kind {
                case .vowel: true
                case .consonant, nil: false
                }
            })
            return try syllable(nucleus: ids[nucleus], onset: Array(ids[..<nucleus]), coda: Array(ids[(nucleus + 1)...]))
        }
    }

    func syllable(nucleus: String, onset: [String] = [], coda: [String] = [], stress: Syllable.Stress = .unannotated) throws -> Syllable {
        try Syllable(coda: coda, nucleus: [nucleus], onset: onset, stress: stress)
    }
}
