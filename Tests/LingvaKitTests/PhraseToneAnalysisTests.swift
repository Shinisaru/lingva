import Foundation
import LingvaKit
import XCTest

final class PhraseToneAnalysisTests: XCTestCase {
    // Rolle & Harry (2025), Table 2, transcribed segmentally here. The test only asserts tone.
    func testKalabariDockingReplacesOnlyTheFinalLinkAndRetainsFusedOrigins() throws {
        let legi = try form("lẹ̀gị̀", nuclei: ["ɛ", "ɪ"], onsets: [["l"], ["g"]])
        let duko = try form("ḍùkó", nuclei: ["u", "o"], onsets: [["ɗ"], ["k"]])
        let first = Analysis.Bearer.syllable(word: 0, syllable: 0)
        let final = Analysis.Bearer.syllable(word: 0, syllable: 1)
        let floating: [Analysis.Occurrence] = [
            .init(id: "agr-H", toneID: "H", source: .grammatical, bearers: []),
            .init(id: "agr-L", toneID: "L", source: .grammatical, bearers: [])
        ]
        let replacement = Analysis(
            occurrences: [.init(id: "lex-L", toneID: "L", source: .lexical, bearers: [first, final])] + floating,
            dockings: [.init(word: 0, occurrenceIDs: ["agr-H", "agr-L"], mode: .replace)]
        )
        let fusion = Analysis(
            occurrences: [
                .init(id: "lex-L", toneID: "L", source: .lexical, bearers: [first]),
                .init(id: "lex-H", toneID: "H", source: .lexical, bearers: [final])
            ] + floating,
            dockings: [.init(word: 0, occurrenceIDs: ["agr-H", "agr-L"], mode: .appendCoalescing)]
        )
        let append = Analysis(
            occurrences: fusion.occurrences,
            dockings: [.init(word: 0, occurrenceIDs: ["agr-H", "agr-L"], mode: .append)]
        )
        let accent = PhonologicalPhrase.Event(label: "H*", anchor: .syllable(word: 0, syllable: 1))
        let phrases = try [(legi.id, "replace", replacement), (duko.id, "coalesce", fusion), (duko.id, "append", append)].map {
            try PhonologicalPhrase(id: $0.1, forms: [$0.0], boundaries: [], intonation: [accent], toneAnalysis: $0.2)
        }
        let profile = try PhrasePhonology(accentLabels: ["H*"])
        let vowels = ["ɛ", "ɪ", "u", "o"].map { ($0, PhonemeFixture.vowel(id: $0)) }
        let consonants = ["l", "g", "ɗ", "k"].map { ($0, PhonemeFixture.consonant(id: $0)) }
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: vowels + consonants),
                                      toneIDs: ["H", "L"], phrasePhonology: profile)
        let language = try language(forms: [legi, duko], phrases: phrases, phonology: phonology)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try language.save(to: url)
        let restored = try Language.load(from: url)
        XCTAssertEqual(restored.phonologicalPhrases, language.phonologicalPhrases)
        let bare = try JSONEncoder().encode(language)
        XCTAssertEqual(try JSONDecoder().decode(Language.self, from: bare).phonologicalPhrases, language.phonologicalPhrases)

        let replaced = try restored.trace(phraseID: "replace")
        let replacedTones = try XCTUnwrap(replaced.prosody.toneTrace)
        XCTAssertEqual(replacedTones.analysis, replacement)
        XCTAssertEqual(replacedTones.analysis.occurrences[0].bearers, [first, final])
        XCTAssertEqual(replacedTones.projected.map(\.targets), [[.init(toneID: "L", occurrenceIDs: ["lex-L"])],
                                                               [.init(toneID: "L", occurrenceIDs: ["lex-L"])]])
        XCTAssertEqual(replacedTones.realized, [
            .init(bearer: first, targets: [.init(toneID: "L", occurrenceIDs: ["lex-L"])]),
            .init(bearer: final, targets: [.init(toneID: "H", occurrenceIDs: ["agr-H"]), .init(toneID: "L", occurrenceIDs: ["agr-L"])])
        ])
        XCTAssertEqual(replaced.prosody.intonation, [.init(source: accent, surfaceAnchor: accent.anchor)])

        let fused = try XCTUnwrap(restored.trace(phraseID: "coalesce", openRight: true).prosody.toneTrace)
        XCTAssertEqual(fused.realized.last?.targets, [.init(toneID: "H", occurrenceIDs: ["lex-H", "agr-H"]),
                                                     .init(toneID: "L", occurrenceIDs: ["agr-L"])])
        let appended = try XCTUnwrap(restored.trace(phraseID: "append").prosody.toneTrace)
        XCTAssertEqual(appended.realized.last?.targets.map(\.toneID), ["H", "H", "L"])
        XCTAssertEqual(appended.realized.last?.targets.map(\.occurrenceIDs), [["lex-H"], ["agr-H"], ["agr-L"]])
    }

    // Chen (2021), examples (10), (11), and (12b). The category s encodes sandhi T3.
    func testMandarinCyclesUseEachSuppliedGroupsSnapshot() throws {
        let third = ["zao", "dian", "zou", "xiang", "mai", "hao", "jiu", "lao", "li"]
        let forms = try third.map { try form($0, nuclei: ["a"], tones: [0: .specified("3")]) } + [
            form("shu", nuclei: ["a"], tones: [0: .specified("1")]),
            form("disyllable", nuclei: ["a", "a"], tones: [0: .specified("3"), 1: .specified("3")])
        ]
        let profile = try PhrasePhonology(toneRules: [.init(target: "3", following: "3", output: "s")])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")], toneIDs: ["1", "3", "s"], phrasePhonology: profile)
        let language = try language(forms: forms, phonology: phonology)
        let control: [([String], [PhonologicalPhrase.ProsodicTier], [PhonologicalPhrase.Boundary], [[String]])] = [
            (["zao", "dian", "zou"], [.init(id: "group", breaks: [2]), .init(id: "phrase", breaks: [])],
             [.word, .word], [["s"], ["s"], ["3"]]),
            (["xiang", "mai", "hao", "jiu"], [.init(id: "group", breaks: [2]), .init(id: "phrase", breaks: [])],
             [.word, .word, .word], [["s"], ["3"], ["s"], ["3"]]),
            (["xiang", "mai", "hao", "jiu"], [.init(id: "phrase", breaks: [])], [.word, .word, .word], [["s"], ["s"], ["s"], ["3"]]),
            (["lao", "li", "mai", "shu"], [.init(id: "group", breaks: [2])], [.word, .word, .word], [["s"], ["3"], ["3"], ["1"]]),
            (["li", "mai"], [.init(id: "phrase", breaks: [])], [.prosodicBreak], [["3"], ["3"]]),
            (["disyllable"], [.init(id: "phrase", breaks: [])], [], [["s", "3"]])
        ]
        try control.enumerated().forEach { index, test in
            let (words, tiers, boundaries, expected) = test
            let phrase = try PhonologicalPhrase(id: "cycle-\(index)", forms: words, boundaries: boundaries, phrasing: tiers,
                                               toneAnalysis: .init(sandhiCycles: tiers.map(\.id)))
            let trace = try language.trace(phrase: phrase)
            XCTAssertEqual(trace.prosody.tones, expected.map { $0.map(PhraseProsody.Tone.specified) })
            XCTAssertEqual(trace.wordTraces.flatMap { $0.prosody?.syllableTones.values.map { $0 } ?? [] }.filter { $0 == .specified("s") }, [])
            XCTAssertThrowsError(try language.trace(phrase: phrase, openRight: true))
            XCTAssertThrowsError(try language.realize(phrase: phrase, openRight: true))
        }
    }

    func testCyclicSandhiPropagatesUnknownToneButPreservesTonelessAndUnavailableTriggers() throws {
        let third = try form("third", nuclei: ["a"], tones: [0: .specified("3")])
        let missing = try form("missing", nuclei: ["a"])
        let empty = try form("toneless", nuclei: ["a"], tones: [0: .toneless])
        let withMora = try PhonologicalForm(id: "mora", syllables: missing.syllables, moraTones: [
            .init(syllableIndex: 0, moraIndex: 0): .specified("3")
        ])
        let profile = try PhrasePhonology(toneRules: [.init(target: "3", following: "3", output: "s")])
        let phonology = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a")], toneIDs: ["3", "s"],
            moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: []), phrasePhonology: profile
        )
        let language = try language(forms: [third, missing, empty, withMora], phonology: phonology)
        let tiers: [PhonologicalPhrase.ProsodicTier] = [.init(id: "group", breaks: [1]), .init(id: "phrase", breaks: [])]
        let controls: [(String, [Analysis.Bearer], [PhraseProsody.Tone])] = [
            ("missing", [], [.undetermined, .undetermined, .unannotated]),
            ("toneless", [], [.specified("s"), .specified("3"), .toneless]),
            ("missing", [.syllable(word: 2, syllable: 0)], [.specified("s"), .specified("3"), .toneless]),
            ("mora", [], [.specified("s"), .specified("3"), .unannotated])
        ]
        try controls.forEach { id, toneless, expected in
            let phrase = try PhonologicalPhrase(
                id: id, forms: [third.id, third.id, id], boundaries: [.word, .word], phrasing: tiers,
                toneAnalysis: .init(tonelessBearers: toneless, sandhiCycles: tiers.map(\.id))
            )
            let trace = try language.trace(phrase: phrase)
            XCTAssertEqual(trace.prosody.tones.flatMap { $0 }, expected)
            let rich = try XCTUnwrap(trace.prosody.toneTrace)
            XCTAssertEqual(rich.undetermined.map(\.targets).map { $0.map(\.toneID) },
                           expected.contains(.undetermined) ? [["3", "s"], ["3", "s"]] : [])
        }
    }

    func testDeletedWordKeepsItsGrammaticalToneFloatingAndMoraLinksProject() throws {
        let pivot = try form("ai", nuclei: ["a", "i"])
        let deleted = try form("a", nuclei: ["a"])
        let delete = try SequenceRule(id: "delete-a", pattern: [.id("a")], output: [])
        let phonology = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i")],
            toneIDs: ["H", "L"], moraicAnalysis: .init(nucleusMoras: ["a": .one, "i": .one], moraicCodas: []),
            sequenceRules: [delete]
        )
        let language = try language(forms: [pivot, deleted], phonology: phonology)
        let lost = Analysis.Bearer.mora(word: 0, syllable: 0, mora: 0)
        let surviving = Analysis.Bearer.mora(word: 0, syllable: 1, mora: 0)
        let analysis = Analysis(occurrences: [
            .init(id: "linked", toneID: "L", source: .lexical, bearers: [lost, surviving]),
            .init(id: "floating", toneID: "H", source: .grammatical, bearers: [])
        ], dockings: [.init(word: 1, occurrenceIDs: ["floating"], mode: .replace)])
        let phrase = try PhonologicalPhrase(id: "forward", forms: [pivot.id, deleted.id], boundaries: [.word], toneAnalysis: analysis)
        let trace = try language.trace(phrase: phrase)
        let tone = try XCTUnwrap(trace.prosody.toneTrace)
        XCTAssertEqual(trace.syllables.map(\.count), [1, 0])
        XCTAssertEqual(tone.analysis.occurrences[0].bearers, [lost, surviving])
        XCTAssertEqual(tone.projected, [.init(bearer: .mora(word: 0, syllable: 0, mora: 0),
                                              targets: [.init(toneID: "L", occurrenceIDs: ["linked"])])])
        XCTAssertEqual(tone.realized, tone.projected)
        XCTAssertEqual(tone.analysis.occurrences.last?.id, "floating")
    }

    func testDockingDistinguishesTonelessFromUnknownAndReplacementResolvesUnknownPrefix() throws {
        let word = try form("a", nuclei: ["a"])
        let profile = try PhrasePhonology(toneRules: [.init(target: "H", following: "H", output: "L")])
        let phonology = try Phonology(phonemes: ["a": PhonemeFixture.vowel(id: "a")], toneIDs: ["H", "L"], phrasePhonology: profile)
        let language = try language(forms: [word], phonology: phonology)
        let host = Analysis.Bearer.syllable(word: 0, syllable: 0)
        let occurrences: [Analysis.Occurrence] = [
            .init(id: "high", toneID: "H", source: .grammatical, bearers: []),
            .init(id: "low", toneID: "L", source: .grammatical, bearers: [])
        ]
        let append = Analysis.Docking(word: 0, occurrenceIDs: ["high"], mode: .appendCoalescing)
        let replace = Analysis.Docking(word: 0, occurrenceIDs: ["low"], mode: .replace)
        let controls: [([Analysis.Bearer], [Analysis.Docking], [[PhraseProsody.Tone]], [String])] = [
            ([host], [append], [[.specified("H")]], ["H"]),
            ([], [append], [[.undetermined]], ["H"]),
            ([], [append, replace], [[.specified("L")]], ["L"])
        ]
        try controls.forEach { toneless, dockings, tones, targets in
            let phrase = try PhonologicalPhrase(
                id: "host", forms: [word.id], boundaries: [],
                toneAnalysis: .init(occurrences: occurrences, tonelessBearers: toneless, dockings: dockings)
            )
            let trace = try language.trace(phrase: phrase)
            let rich = try XCTUnwrap(trace.prosody.toneTrace)
            XCTAssertEqual(trace.prosody.tones, tones)
            XCTAssertEqual(rich.projected, toneless.map { .init(bearer: $0, targets: []) })
            XCTAssertEqual(rich.realized.first?.targets.map(\.toneID), targets)
            XCTAssertEqual(rich.incompleteBearers, tones == [[.undetermined]] ? [host] : [])
        }
        let right = Analysis.Bearer.syllable(word: 1, syllable: 0)
        let tier = PhonologicalPhrase.ProsodicTier(id: "phrase", breaks: [])
        let phrase = try PhonologicalPhrase(
            id: "incomplete-donor", forms: [word.id, word.id], boundaries: [.word], phrasing: [tier],
            toneAnalysis: .init(
                occurrences: occurrences + [.init(id: "initial", toneID: "H", source: .lexical, bearers: [host])],
                dockings: [.init(word: 1, occurrenceIDs: ["high"], mode: .append)], sandhiCycles: [tier.id]
            )
        )
        let trace = try language.trace(phrase: phrase)
        XCTAssertEqual(trace.prosody.tones, [[.undetermined], [.undetermined]])
        let rich = try XCTUnwrap(trace.prosody.toneTrace)
        XCTAssertEqual(rich.incompleteBearers, [right])
        XCTAssertEqual(rich.undetermined, [.init(bearer: host, targets: [
            .init(toneID: "H", occurrenceIDs: ["initial"]), .init(toneID: "L", occurrenceIDs: ["initial"])
        ])])
    }

    func testToneValidationLocatesOriginalEntriesInStandaloneAndOwningLanguage() throws {
        let decoder = JSONDecoder()
        let bad = #"{"dockings":[],"occurrences":[{"id":"L","tone":"L","source":"lexical","bearers":[{"kind":"syllable","word":0,"syllable":0},{"kind":"mora","word":0,"syllable":0,"mora":-1}]}],"sandhiCycles":[],"tonelessBearers":[]}"#
        XCTAssertThrowsError(try decoder.decode(Analysis.self, from: Data(bad.utf8))) { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return XCTFail("Expected a located decoding error: \(error)") }
            XCTAssertEqual(context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue },
                           ["occurrences", "0", "bearers", "1", "mora"])
        }
        let badDocking = Analysis(dockings: [.init(word: 0, occurrenceIDs: ["absent"], mode: .append)])
        XCTAssertThrowsError(try JSONEncoder().encode(badDocking))
        let analysis = Analysis(occurrences: [.init(id: "L", toneID: "L", source: .grammatical, bearers: [])],
                                dockings: [.init(word: 0, occurrenceIDs: ["L"], mode: .replace)])
        let snakeEncoder = JSONEncoder()
        snakeEncoder.keyEncodingStrategy = .convertToSnakeCase
        let snakeDecoder = JSONDecoder()
        snakeDecoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertEqual(try snakeDecoder.decode(Analysis.self, from: snakeEncoder.encode(analysis)), analysis)
        let word = try form("v", nuclei: ["a"])
        let phonology = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a")], toneIDs: ["L"],
            moraicAnalysis: .init(nucleusMoras: ["a": .one], moraicCodas: [])
        )
        let language = try language(forms: [word], phonology: phonology)
        let invalid: [(String, Analysis.Bearer, [String])] = [
            ("H", .syllable(word: 0, syllable: 0), ["occurrences", "0", "tone"]),
            ("L", .mora(word: 0, syllable: 0, mora: 1), ["occurrences", "0", "bearers", "0", "mora"]),
            ("L", .syllable(word: 0, syllable: 1), ["occurrences", "0", "bearers", "0", "syllable"])
        ]
        try invalid.forEach { id, bearer, suffix in
            let phrase = try PhonologicalPhrase(
                id: "p", forms: [word.id], boundaries: [],
                toneAnalysis: .init(occurrences: [.init(id: "lexical", toneID: id, source: .lexical, bearers: [bearer])])
            )
            let entryPoints: [() throws -> Int] = [
                { try language.realize(phrase: phrase).count },
                { try language.trace(phrase: phrase).syllables.count },
                { try self.language(forms: [word], phrases: [phrase], phonology: phonology).phonologicalPhrases.count }
            ]
            entryPoints.forEach { entryPoint in
                do {
                    _ = try entryPoint()
                    XCTFail("Expected validation to reject the tone analysis")
                } catch LanguageConfigurationError.invalidField(_, let path, _) {
                    XCTAssertEqual(path, ["phonologicalPhrases", "p", "toneAnalysis"] + suffix)
                } catch {
                    XCTFail("Expected a located language error: \(error)")
                }
            }
        }
    }
}

private extension PhraseToneAnalysisTests {
    typealias Analysis = PhraseToneAnalysis

    func form(
        _ id: String, nuclei: [String], onsets: [[String]] = [], tones: [Int: PhonologicalForm.Tone] = [:]
    ) throws -> PhonologicalForm {
        let syllables = try nuclei.enumerated().map { index, nucleus in
            try Syllable(nucleus: [nucleus], onset: onsets.isEmpty ? [] : onsets[index], stress: .unannotated)
        }
        return try PhonologicalForm(id: id, syllables: syllables, syllableTones: tones)
    }

    func language(forms: [PhonologicalForm], phrases: [PhonologicalPhrase] = [], phonology: Phonology) throws -> Language {
        try Language(
            id: "tone-test", name: "Tone test", phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
            phonologicalPhrases: Dictionary(uniqueKeysWithValues: phrases.map { ($0.id, $0) }), phonology: phonology
        )
    }
}
