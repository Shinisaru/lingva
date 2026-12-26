import Foundation
import LingvaKit
import XCTest

final class OrderedProcessTests: XCTestCase {
    func testConditionalAdjacentCopyDistinguishesTheTriggerFromTheValueDonor() throws {
        let search = SegmentSearch(direction: .next, domain: .sameSyllable, eligible: .id("i"),
                                   transparent: [.id("t")], blockers: [])
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .sameSyllable)
        let rule = AllophonicRule.FeatureChange(conditions: [], trigger: search, operation: .copy(.nasality, from: previous))
        let phonology = try Phonology(phonemes: inventory, surfaceProfiles: ["a": SurfaceProfile(rules: [rule])])
        let word = try [Syllable(nucleus: ["ĩ", "a", "t", "i"], stress: .unstressed)]
        let result = try phonology.trace(phonologicalWord: word)
        XCTAssertEqual(result.syllables[0].nucleus[1], .realized(Phone("ã")))
        XCTAssertEqual(result.guaranteedChanges.count, 1)
        let change = try XCTUnwrap(result.guaranteedChanges.first)
        XCTAssertEqual(change.targetIndex, 1)
        XCTAssertEqual(change.triggerIndex, 3)
        XCTAssertEqual(change.donorIndex, 0)
        XCTAssertNil(change.stageID)
    }

    func testDerivedClassMembershipAndNeighbourConditionsUseTheSelectedStageInput() throws {
        let nasal = PhonemeClass(id: "nasal-vowels", predicates: [.isVowel, .nasality(.nasal)])
        let next = AllophonicRule.Neighbour(direction: .next, domain: .sameSyllable)
        let search = SegmentSearch(direction: .next, domain: .sameSyllable, eligible: .memberOf(nasal.id),
                                   transparent: [], blockers: [])
        let changeDonor = AllophonicRule.FeatureChange(conditions: [], stageID: "nasalize", operation: .set(.nasality(.nasal)))
        let lengthen = AllophonicRule.FeatureChange(
            conditions: [.neighbour(next, matches: .feature(.nasality(.nasal)))],
            stageID: "lengthen", trigger: search, operation: .set(.quantity(.long))
        )
        let word = try [Syllable(nucleus: ["a", "i"], stress: .unstressed)]
        let inputs: [(ProcessStage.Input, String)] = [(.underlying, "a"), (.previousStage, "aː")]
        try inputs.forEach { input, expected in
            let phonology = try Phonology(
                phonemeClasses: [nasal.id: nasal], phonemes: inventory,
                surfaceProfiles: ["a": SurfaceProfile(rules: [lengthen]), "i": SurfaceProfile(rules: [changeDonor])],
                processStages: [.init(id: "nasalize", input: .underlying), .init(id: "lengthen", input: input)]
            )
            let trace = try phonology.trace(phonologicalWord: word)
            XCTAssertEqual(trace.syllables[0].nucleus, [.realized(Phone(expected)), .realized(Phone("ĩ"))])
            let applied = trace.guaranteedChanges.first { $0.rule == lengthen }
            XCTAssertEqual(applied?.triggerIndex, input == .previousStage ? 1 : nil)
            XCTAssertNil(applied?.donorIndex)
        }
    }

    func testFeedingAcrossSyllablesRequiresReadingAnEarlierStage() throws {
        let word = try [Syllable(nucleus: ["a"], stress: .unstressed), Syllable(nucleus: ["i"], onset: ["t"], stress: .primary)]
        let nasalize = AllophonicRule.FeatureChange(conditions: [.stress(.primary)], stageID: "nasalize", operation: .set(.nasality(.nasal)))
        let configurations: [(String, [ProcessStage], String)] = [
            ("harmony", [.init(id: "nasalize", input: .underlying), .init(id: "harmony", input: .previousStage)], "ã"),
            ("harmony", [.init(id: "nasalize", input: .underlying), .init(id: "harmony", input: .underlying)], "a"),
            ("nasalize", [.init(id: "nasalize", input: .previousStage)], "a")
        ]
        try configurations.forEach { stageID, stages, expected in
            let spread = AllophonicRule.FeatureChange(conditions: [], stageID: stageID, trigger: followingVowel, operation: .copyFromTrigger(.nasality))
            let phonology = try Phonology(
                phonemes: inventory, surfaceProfiles: ["a": SurfaceProfile(rules: [spread]), "i": SurfaceProfile(rules: [nasalize])],
                processStages: stages
            )
            let result = try phonology.trace(phonologicalWord: word)
            XCTAssertEqual(try phonology.realize(phonologicalWord: word), result.syllables)
            XCTAssertEqual(result.syllables.map(\.nucleus), [[.realized(Phone(expected))], [.realized(Phone("ĩ"))]])
            XCTAssertEqual(result.guaranteedChanges.count, 2)
            let change = try XCTUnwrap(result.guaranteedChanges.first { $0.targetIndex == 0 })
            XCTAssertEqual(change.rule, spread)
            XCTAssertEqual(change.stageID, stageID)
            XCTAssertEqual(change.triggerIndex, 2)
            XCTAssertEqual(change.donorIndex, 2)
            let donorChange = try XCTUnwrap(result.guaranteedChanges.first { $0.targetIndex == 2 })
            XCTAssertEqual(donorChange.rule, nasalize)
            XCTAssertEqual(donorChange.stageID, "nasalize")
            XCTAssertNil(donorChange.donorIndex)
            XCTAssertNil(donorChange.triggerIndex)
            XCTAssertTrue(result.possibleChanges.isEmpty)
        }
    }

    func testFixedPhoneTranscriptionDoesNotSupplyFeaturesToLaterStages() throws {
        let spread = AllophonicRule.FeatureChange(conditions: [], stageID: "harmony", trigger: followingVowel, operation: .copyFromTrigger(.nasality))
        // The donor's authored fixed output looks nasal, while its declared phonemic nasality is oral.
        let phonology = try Phonology(
            phonemeRules: ["i": [.init(conditions: [], output: Phone("ĩ"))]], phonemes: inventory,
            surfaceProfiles: ["a": SurfaceProfile(rules: [spread])], processStages: [.init(id: "harmony", input: .previousStage)]
        )
        let word = try [Syllable(nucleus: ["a", "i"], stress: .unstressed)]
        XCTAssertEqual(try phonology.realize(phonologicalWord: word)[0].nucleus, [.realized(Phone("a")), .realized(Phone("ĩ"))])
    }

    func testGuaraniKytiCopiesNasalityAcrossTAfterReopening() throws {
        // Russell, “A corpus-based study of variation in and extension of two Paraguayan Guaraní nasalisation patterns”, (9a).
        // In kytĩ 'cut', nasality on the unstressed central vowel is supplied by the stressed nasal vowel.
        let nasalVowels = PhonemeClass(id: "nasal-vowels", predicates: [.isVowel, .nasality(.nasal)])
        let voicelessStops = PhonemeClass(id: "voiceless-stops", predicates: [.consonant(.manner(.stop)), .phonation(.voiceless)])
        let search = SegmentSearch(direction: .next, domain: .samePhonologicalWord, eligible: .memberOf(nasalVowels.id),
                                   transparent: [.memberOf(voicelessStops.id)], blockers: [])
        let harmony = AllophonicRule.FeatureChange(conditions: [.stress(.unstressed)], stageID: "nasalization",
                                                   trigger: search, operation: .copyFromTrigger(.nasality))
        let profile = try SurfaceProfile(rules: [harmony], overrides: [.init(values: [.nasality(.nasal)], phone: Phone("ɨ̃"))])
        let phonemes = [vowel("y", height: .close, backness: .central, nasality: .unspecified),
                        vowel("ĩ", height: .close, nasality: .nasal), consonant("k", place: .velar), consonant("t", place: .alveolar)]
        let phonology = try Phonology(
            phonemeClasses: [nasalVowels.id: nasalVowels, voicelessStops.id: voicelessStops],
            phonemeRules: ["k", "t", "ĩ"].reduce(into: [:]) { $0[$1] = [.init(conditions: [], output: Phone($1))] },
            phonemes: Dictionary(uniqueKeysWithValues: phonemes.map { ($0.id, $0) }),
            surfaceProfiles: ["y": profile], processStages: [.init(id: "nasalization", input: .underlying)]
        )
        let form = try PhonologicalForm(id: "cut", syllables: [
            Syllable(nucleus: ["y"], onset: ["k"], stress: .unstressed), Syllable(nucleus: ["ĩ"], onset: ["t"], stress: .primary)
        ])
        let language = try Language(id: "gug", name: "Paraguayan Guaraní", phonologicalForms: [form.id: form], phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let restored = try Language.load(from: url)
        let word = try XCTUnwrap(restored.phonologicalForms["cut"]).syllables
        let result = try restored.phonology.trace(phonologicalWord: word)
        XCTAssertEqual(result.syllables.map(\.nucleus), [[.realized(Phone("ɨ̃"))], [.realized(Phone("ĩ"))]])
        XCTAssertEqual(result.syllables.map(\.onset), [[.realized(Phone("k"))], [.realized(Phone("t"))]])
        XCTAssertEqual(restored.phonology.phonemes["y"]?.nasality, .unspecified)
        XCTAssertEqual(result.guaranteedChanges.count, 1)
        let change = try XCTUnwrap(result.guaranteedChanges.first)
        XCTAssertEqual(change.targetIndex, 1)
        XCTAssertEqual(change.donorIndex, 3)
        XCTAssertEqual(change.triggerIndex, 3)
        XCTAssertEqual(change.rule, harmony)
    }

    func testNonlocalRuleRequiresAWordAndAcceptsAOneSyllableWord() throws {
        let phonology = try harmony(using: followingVowel)
        let syllable = try Syllable(nucleus: ["a"], stress: .unstressed)
        XCTAssertThrowsError(try phonology.realize(syllable)) { XCTAssertTrue($0 is CompletePhonologicalWordRequiredError) }
        XCTAssertEqual(try phonology.realize(phonologicalWord: [syllable])[0].nucleus, [.realized(Phone("a"))])
    }

    func testPreviousDirectionAndSyllableAndOnsetDomainsUseOccurrenceBoundaries() throws {
        let vowelBefore = SegmentSearch(direction: .previous, domain: .samePhonologicalWord, eligible: .feature(.isVowel),
                                        transparent: [.id("t")], blockers: [])
        let word = try [Syllable(nucleus: ["ĩ"], stress: .primary), Syllable(nucleus: ["a"], onset: ["t"], stress: .unstressed)]
        let acrossWord = try harmony(using: vowelBefore).trace(phonologicalWord: word)
        XCTAssertEqual(acrossWord.syllables[1].nucleus, [.realized(Phone("ã"))])
        XCTAssertEqual(acrossWord.guaranteedChanges.first?.donorIndex, 0)
        let syllableSearch = SegmentSearch(direction: .previous, domain: .sameSyllable, eligible: .feature(.isVowel),
                                           transparent: [.id("t")], blockers: [])
        XCTAssertEqual(try harmony(using: syllableSearch).realize(phonologicalWord: word)[1].nucleus, [.realized(Phone("a"))])
        let onsetSearch = SegmentSearch(direction: .previous, domain: .sameOnset, eligible: .feature(.isVowel),
                                        transparent: [.id("t")], blockers: [])
        let sameOnset = try Syllable(nucleus: ["i"], onset: ["ĩ", "t", "a"], stress: .unstressed)
        let targetInNucleus = try Syllable(nucleus: ["a"], onset: ["ĩ", "t"], stress: .unstressed)
        let onsets = try harmony(using: onsetSearch)
        XCTAssertEqual(try onsets.realize(phonologicalWord: [sameOnset])[0].onset[2], .realized(Phone("ã")))
        XCTAssertEqual(try onsets.realize(phonologicalWord: [targetInNucleus])[0].nucleus, [.realized(Phone("a"))])
    }

    func testSearchSelectsTheNearestEligibleOccurrenceAndStopsAtABlockerOrUnclassifiedSegment() throws {
        let search = SegmentSearch(direction: .next, domain: .samePhonologicalWord, eligible: .feature(.isVowel),
                                   transparent: [.id("t"), .id("k")], blockers: [.id("k"), .id("i")])
        let phonology = try harmony(using: search)
        let target = try Syllable(nucleus: ["a"], stress: .unstressed)
        let nasal = try Syllable(nucleus: ["ĩ"], onset: ["t", "t"], stress: .primary)
        let open = try phonology.trace(phonologicalWord: [target, nasal])
        XCTAssertEqual(open.syllables[0].nucleus, [.realized(Phone("ã"))])
        XCTAssertEqual(open.guaranteedChanges.first?.donorIndex, 3)

        // The repeated /a/ is the nearest vowel. It copies from /ĩ/ in the same pass.
        let repeated = try phonology.trace(phonologicalWord: [target, target, nasal])
        XCTAssertEqual(repeated.syllables.prefix(2).map(\.nucleus), [[.realized(Phone("a"))], [.realized(Phone("ã"))]])
        XCTAssertEqual(repeated.guaranteedChanges.first { $0.targetIndex == 0 }?.donorIndex, 1)
        XCTAssertEqual(repeated.guaranteedChanges.first { $0.targetIndex == 1 }?.donorIndex, 4)

        // /k/ matches both blocker and transparency, /i/ both blocker and eligibility, /s/ neither.
        try ["k", "i", "s"].forEach { intervening in
            let blocked = try Syllable(nucleus: ["ĩ"], onset: [intervening], stress: .primary)
            let trace = try phonology.trace(phonologicalWord: [target, blocked])
            XCTAssertEqual(trace.syllables[0].nucleus, [.realized(Phone("a"))], intervening)
            XCTAssertTrue(trace.guaranteedChanges.isEmpty, intervening)
        }
    }

    func testTransparentConsonantsWithUncertainLengthsDoNotObscureAVowelDonor() throws {
        let stops = PhonemeClass(id: "stops", predicates: [.consonant(.manner(.stop))])
        let search = SegmentSearch(direction: .next, domain: .samePhonologicalWord, eligible: .feature(.isVowel),
                                   transparent: [.memberOf(stops.id)], blockers: [])
        let spread = AllophonicRule.FeatureChange(conditions: [], stageID: "spread", trigger: search, operation: .copyFromTrigger(.nasality))
        let lengthen = AllophonicRule.FeatureChange(conditions: [.stress(.primary)], stageID: "length", operation: .set(.quantity(.long)))
        let transcriptions: Set<SurfaceProfile.Transcription> = [
            .init(values: [.quantity(.long)], phone: Phone("tː")), .init(values: [.quantity(.short)], phone: Phone("t"))
        ]
        let phonology = try Phonology(
            phonemeClasses: [stops.id: stops], phonemes: inventory,
            surfaceProfiles: ["a": SurfaceProfile(rules: [spread]), "t": SurfaceProfile(rules: [lengthen], overrides: transcriptions)],
            processStages: [.init(id: "length", input: .underlying), .init(id: "spread", input: .previousStage)]
        )
        let transparent = try Syllable(nucleus: ["t"], stress: .unannotated)
        let run = Array(repeating: transparent, count: 10)
        let word = try [Syllable(nucleus: ["a"], stress: .unstressed)] + run + [Syllable(nucleus: ["ĩ"], stress: .primary)]
        let result = try phonology.trace(phonologicalWord: word)
        XCTAssertEqual(result.syllables[0].nucleus, [.realized(Phone("ã"))])
        XCTAssertEqual(result.guaranteedChanges.first?.donorIndex, run.count + 1)
        XCTAssertEqual(result.possibleChanges.count, run.count)
        XCTAssertTrue(result.syllables.dropFirst().dropLast().allSatisfy { $0.nucleus == [.undetermined] })
    }

    func testUnannotatedStressRemainsCorrelatedAcrossTargetsAndStages() throws {
        let primaryNasal = AllophonicRule.FeatureChange(conditions: [.stress(.primary)], stageID: "nasalize", operation: .set(.nasality(.nasal)))
        let search = SegmentSearch(direction: .next, domain: .sameSyllable, eligible: .feature(.nasality(.nasal)),
                                   transparent: [], blockers: [])
        let secondaryCopy = AllophonicRule.FeatureChange(conditions: [.stress(.secondary)], stageID: "spread",
                                                         trigger: search, operation: .copyFromTrigger(.nasality))
        let phonology = try Phonology(phonemes: inventory,
                                      surfaceProfiles: ["i": SurfaceProfile(rules: [primaryNasal]), "a": SurfaceProfile(rules: [secondaryCopy])],
                                      processStages: [.init(id: "nasalize", input: .underlying), .init(id: "spread", input: .previousStage)])
        let trace = try phonology.trace(phonologicalWord: [Syllable(nucleus: ["a", "i"], stress: .unannotated)])
        // The only donor becomes nasal under primary stress. Its own syllable cannot simultaneously be secondary.
        XCTAssertEqual(trace.syllables[0].nucleus, [.realized(Phone("a")), .undetermined])
        XCTAssertTrue(trace.guaranteedChanges.isEmpty)
        XCTAssertEqual(trace.possibleChanges.map(\.rule), [primaryNasal])
    }

    func testUnknownStressCanLeaveThePhoneCertainAndOnlyOneChangeOptional() throws {
        let optional = AllophonicRule.FeatureChange(conditions: [.stress(.primary)], stageID: "length", operation: .set(.quantity(.short)))
        let certain = AllophonicRule.FeatureChange(conditions: [], stageID: "nasalize", operation: .set(.nasality(.nasal)))
        let phonology = try Phonology(
            phonemes: inventory, surfaceProfiles: ["a": SurfaceProfile(rules: [certain, optional])],
            processStages: [.init(id: "nasalize", input: .underlying), .init(id: "length", input: .underlying)]
        )
        let trace = try phonology.trace(phonologicalWord: [Syllable(nucleus: ["a"], stress: .unannotated)])
        XCTAssertEqual(trace.syllables[0].nucleus, [.realized(Phone("ã"))])
        XCTAssertEqual(trace.guaranteedChanges.map(\.rule), [certain])
        XCTAssertEqual(trace.possibleChanges.map(\.rule), [optional])
    }

    func testUnspecifiedNearestDonorRaisesALocatedFailure() throws {
        let syllable = try Syllable(nucleus: ["a", "t", "unknown", "ĩ"], stress: .primary)
        XCTAssertThrowsError(try harmony(using: followingVowel).realize(phonologicalWord: [syllable])) {
            XCTAssertEqual($0 as? SurfaceRealizationError, .init(target: "a", index: 0, reason: .unspecifiedDonor(feature: .nasality, id: "unknown")))
        }
    }
}

private extension OrderedProcessTests {
    func consonant(_ id: String, place: Consonant.PlaceOfArticulation, manner: Consonant.MannerOfArticulation = .stop) -> Phoneme {
        let articulation = Consonant(manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unaspirated)
        return Phoneme(id: id, kind: .consonant(articulation), phonation: .voiceless, nasality: .oral, quantity: .short)
    }

    var followingVowel: SegmentSearch {
        SegmentSearch(direction: .next, domain: .samePhonologicalWord, eligible: .feature(.isVowel), transparent: [.id("t")], blockers: [])
    }

    func harmony(using search: SegmentSearch) throws -> Phonology {
        let rule = AllophonicRule.FeatureChange(conditions: [], trigger: search, operation: .copyFromTrigger(.nasality))
        return try Phonology(phonemes: inventory, surfaceProfiles: ["a": SurfaceProfile(rules: [rule])])
    }

    var inventory: [Phoneme.ID: Phoneme] {
        let segments = [vowel("a"), vowel("i", height: .close), vowel("ĩ", height: .close, nasality: .nasal),
                        vowel("unknown", nasality: .unspecified), consonant("k", place: .velar), consonant("t", place: .alveolar),
                        consonant("s", place: .alveolar, manner: .fricative)]
        return Dictionary(uniqueKeysWithValues: segments.map { ($0.id, $0) })
    }

    func vowel(_ id: String, height: Vowel.Height = .open, backness: Vowel.Backness = .front, nasality: Phoneme.Nasality = .oral) -> Phoneme {
        let quality = Vowel.Quality(height: height, backness: backness, rounding: .unrounded, tongueRoot: .unmarked)
        return Phoneme(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: nasality, quantity: .short)
    }
}
