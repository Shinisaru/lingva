import Foundation
import LingvaKit

@main
struct QuickStart {
    static func main() throws {
        let p = Phoneme(
            id: "p",
            kind: .consonant(.init(
                manner: .stop, primaryPlace: .bilabial, airstream: .pulmonicEgressive, aspiration: .unspecified
            )),
            phonation: .voiceless, nasality: .oral, quantity: .unmarked
        )
        let s = Phoneme(
            id: "s",
            kind: .consonant(.init(
                manner: .fricative, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated
            )),
            phonation: .voiceless, nasality: .oral, quantity: .unmarked
        )
        let n = Phoneme(
            id: "n",
            kind: .consonant(.init(
                manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unaspirated
            )),
            phonation: .modal, nasality: .nasal, quantity: .unmarked
        )
        let vowel = Phoneme(
            id: "ɪ",
            kind: .vowel(.init(initialQuality: .init(
                height: .nearClose, backness: .nearFront, rounding: .unrounded, tongueRoot: .unmarked
            ))),
            phonation: .modal, nasality: .oral, quantity: .unmarked
        )

        let aspirate = AllophonicRule(
            conditions: [.firstInOnset, .inStressedSyllable], output: Phone("pʰ")
        )
        let pRules = try AllophonicRuleSet(elsewhere: Phone("p"), rules: [aspirate])
        let inventory = [p, s, n, vowel]
        let phonology = try Phonology(
            allophonicRules: [p.id: pRules],
            phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) })
        )

        let pin = try Syllable(coda: [n.id], nucleus: [vowel.id], onset: [p.id], stress: .primary)
        let spin = try Syllable(coda: [n.id], nucleus: [vowel.id], onset: [s.id, p.id], stress: .primary)
        let forms = try [
            "pin": PhonologicalForm(id: "pin", syllables: [pin]),
            "spin": PhonologicalForm(id: "spin", syllables: [spin])
        ]
        let standard = try Language(
            id: "example-english", name: "English aspiration example", phonologicalForms: forms, phonology: phonology
        )
        let related = Language(
            id: "related-variety", name: "Related example variety", phonology: phonology,
            relations: [.init(kind: .dialectOf, targetLanguageID: standard.id)]
        )
        let collection = try LanguageConfiguration(entries: [
            .init(language: standard, familyName: "Example family"),
            .init(language: related, familyName: "Example family")
        ])

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        let collectionURL = directory.appendingPathComponent("languages.json")
        try collection.save(to: collectionURL)
        let reopened = try LanguageConfiguration.load(from: collectionURL)
        precondition(reopened.entries == collection.entries)
        precondition(reopened.families.first?.members.map(\.id) == [standard.id, related.id])
        precondition(reopened.languages.last?.relations == related.relations)
        print("Round-tripped \(reopened.languages.count) varieties in \(reopened.families.count) family.")

        let singleURL = directory.appendingPathComponent("language.json")
        try standard.save(to: singleURL)
        let language = try Language.load(from: singleURL)
        precondition(language == standard)

        let pinOutput = try language.realize(formID: "pin")
        let spinOutput = try language.realize(formID: "spin")
        precondition(pinOutput[0].onset == [.realized(Phone("pʰ"))])
        precondition(spinOutput[0].onset == [.unmapped, .realized(Phone("p"))])

        for (formID, output) in [("pin", pinOutput), ("spin", spinOutput)] {
            let phones = output[0].onset.compactMap { realization -> Phone? in
                switch realization {
                case .realized(let phone): phone
                default: nil
                }
            }
            print("\(formID) has [\(phones.map(\.id).joined())] for /p/.")
        }

        do {
            _ = try Language.load(from: collectionURL)
            preconditionFailure("Expected the single-language loader to reject a collection")
        } catch let error as LanguageConfigurationError {
            precondition(error == .expectedSingleLanguage(actual: 2))
            print(error.localizedDescription)
        }
    }
}
