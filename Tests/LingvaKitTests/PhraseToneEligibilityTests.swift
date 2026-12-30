import LingvaKit
import XCTest

final class PhraseToneEligibilityTests: XCTestCase {
    func testInsertedInitialSyllableBlocksSandhiBeforeAlignedT3() throws {
        let insertion = try SequenceRule(id: "insert", pattern: [.id("i")], atStart: true, output: [
            .init(material: .phone(Phone("ə"), sources: []), placement: .newSyllable(group: 0, constituent: .nucleus),
                  moras: .specified([.new])),
            .init(material: .input(0), placement: .input(0), moras: .inherit(0))
        ])
        let syllable = try Syllable(nucleus: ["i"], stress: .unstressed)
        let following = try PhonologicalForm(id: "following", syllables: [syllable], syllableTones: [0: .specified("T3")])
        let result = try trace(before: following, sequenceRules: [insertion])
        XCTAssertEqual(result.wordTraces[1].alignment.syllableSources, [nil, 0])
        XCTAssertEqual(result.prosody.tones, [[.specified("T3")], [.unannotated, .specified("T3")]])
    }

    func testLexicalMoraToneExcludesSyllableTriggerOnlyOnItsOwnSyllable() throws {
        let syllable = try Syllable(nucleus: ["i"], stress: .unstressed)
        let address = MoraAddress(syllableIndex: 0, moraIndex: 0)
        let following = try PhonologicalForm(id: "following", syllables: [syllable], moraTones: [address: .specified("T2")])
        let result = try trace(before: following)
        XCTAssertEqual(result.wordTraces[1].prosody?.moraTones[address], .specified("T2"))
        XCTAssertEqual(result.prosody.tones, [[.specified("T3")], [.unannotated]])

        let second = MoraAddress(syllableIndex: 1, moraIndex: 0)
        let otherSyllable = try PhonologicalForm(id: "following", syllables: [syllable, syllable], moraTones: [second: .specified("T2")])
        XCTAssertEqual(try trace(before: otherSyllable).prosody.tones, [[.undetermined], [.unannotated, .unannotated]])
    }
}

private extension PhraseToneEligibilityTests {
    func trace(before following: PhonologicalForm, sequenceRules: [SequenceRule] = []) throws -> PhraseRealizationTrace {
        let target = try PhonologicalForm(id: "target", syllables: [Syllable(nucleus: ["a"], stress: .unstressed)],
                                          syllableTones: [0: .specified("T3")])
        let phonology = try Phonology(
            phonemes: ["a": PhonemeFixture.vowel(id: "a"), "i": PhonemeFixture.vowel(id: "i")], toneIDs: ["T2", "T3"],
            moraicAnalysis: MoraicAnalysis(nucleusMoras: ["a": .one, "i": .one], moraicCodas: []), sequenceRules: sequenceRules,
            phrasePhonology: PhrasePhonology(toneRules: [.init(target: "T3", following: "T3", output: "T2")])
        )
        let language = try Language(id: "test", name: "Tone eligibility", phonologicalForms: [target.id: target, following.id: following],
                                    phonology: phonology)
        return try language.trace(phrase: PhonologicalPhrase(id: "reading", forms: [target.id, following.id], boundaries: [.word]))
    }
}
