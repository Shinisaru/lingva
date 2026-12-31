import Foundation
import LingvaKit

@main
struct K01Baseline {
    static func main() throws {
        let arguments = Array(CommandLine.arguments.dropFirst())
        precondition((1...2).contains(arguments.count), "Usage: K01Baseline output-directory [frozen-json]")
        let directory = URL(fileURLWithPath: arguments[0], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fixture = try Fixture()
        let original = try fixture.configuration()
        let before = try fixture.inspect(original)
        let path = directory.appendingPathComponent("schema33.json")
        try original.save(to: path)
        let bytes = try Data(contentsOf: path)
        let reopened = try LanguageConfiguration.load(from: path)
        let after = try fixture.inspect(reopened)
        precondition(reopened.entries == original.entries && after == before, "Reload changed the baseline")

        let replay = directory.appendingPathComponent("reopened.json")
        try reopened.save(to: replay)
        let savedAgain = try Data(contentsOf: replay)
        precondition(bytes == savedAgain, "Reloaded configuration saved different bytes")
        if arguments.count == 2 {
            let frozen = try Data(contentsOf: URL(fileURLWithPath: arguments[1]))
            precondition(bytes == frozen, "Fresh save differed from the frozen schema 33 bytes")
        }
        let negative = try fixture.checkRejectedSavedForm(bytes, in: directory)
        before.forEach { print($0) }
        print("Reload reproduced all supplied, stored and discovered results.")
        print("Schema 33 family attachment and \(bytes.count) save bytes verified.")
        print(negative)
    }
}

private struct Fixture {
    struct Search {
        let ids: [String]
        let legal: [String]
        let preferred: [String]
    }

    let forms: [String: PhonologicalWord]
    let searches = [
        Search(ids: ["t", "a", "n"], legal: ["tan"], preferred: ["tan"]),
        Search(ids: ["t", "a", "n", "a"], legal: ["ta-na", "tan-a"], preferred: ["ta-na"]),
        Search(ids: ["a", "t", "a", "n"], legal: ["a-tan"], preferred: ["a-tan"]),
        Search(ids: ["a", "t", "a", "n", "a"], legal: ["a-ta-na", "a-tan-a"], preferred: ["a-ta-na"]),
        Search(ids: ["a", "i"], legal: ["a-i-separate", "a-i-shared"], preferred: ["a-i-separate", "a-i-shared"]),
        Search(ids: ["ai-diphthong"], legal: ["ai-single"], preferred: ["ai-single"])
    ]

    init() throws {
        let a = try Syllable(nucleus: ["a"], stress: .unannotated)
        let i = try Syllable(nucleus: ["i"], stress: .unannotated)
        let na = try Syllable(nucleus: ["a"], onset: ["n"], stress: .unannotated)
        let ta = try Syllable(nucleus: ["a"], onset: ["t"], stress: .unannotated)
        let tan = try Syllable(coda: ["n"], nucleus: ["a"], onset: ["t"], stress: .unannotated)
        forms = try [
            "tan": [tan], "ta-na": [ta, na], "tan-a": [tan, a],
            "a-tan": [a, tan], "a-ta-na": [a, ta, na], "a-tan-a": [a, tan, a],
            "a-i-separate": [a, i],
            "a-i-shared": [Syllable(nucleus: ["a", "i"], stress: .unannotated)],
            "ai-single": [Syllable(nucleus: ["ai-diphthong"], stress: .unannotated)]
        ]
    }
}

private extension Fixture {
    static let baselineID = "k01-baseline"
    static let controlID = "k01-final-juncture"
    static let familyID = "k01-family"
    static let familyName = "Synthetic K01 family"

    func checkRejectedSavedForm(_ bytes: Data, in directory: URL) throws -> String {
        var document = try jsonObject(bytes)
        guard var varieties = document["data"] as? [[String: Any]], varieties.count == 2,
              let originalForms = varieties[0]["phonologicalForms"] as? [String: Any],
              let tan = originalForms["tan"], var restrictedForms = varieties[1]["phonologicalForms"] as? [String: Any] else {
            preconditionFailure("Missing fixture form records")
        }
        let previous = restrictedForms.updateValue(tan, forKey: "tan")
        precondition(previous == nil)
        varieties[1]["phonologicalForms"] = restrictedForms
        document["data"] = varieties
        let rejected = directory.appendingPathComponent("rejected.json")
        try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys]).write(to: rejected)

        do {
            _ = try LanguageConfiguration.load(from: rejected)
            preconditionFailure("Loader accepted tan with the word-final juncture ban")
        } catch LanguageConfigurationError.invalidField(let id, let path, let reason) {
            let expected = ["data", "1", "phonologicalForms", "tan", "syllables", "0", "coda", "0"]
            precondition(id == Self.controlID && path == expected, "Unexpected owner or path: \(String(describing: id)) \(path)")
            precondition(reason == finalContactViolation(syllable: 0).localizedDescription, reason)
            return "Rejected stored tan at \(Self.controlID) \(path.joined(separator: "/"))."
        }
    }

    func configuration() throws -> LanguageConfiguration {
        let entries = try [false, true].map { restricted in
            let profile = try phonology(restricted: restricted)
            let stored = try forms.filter { !restricted || forbiddenIndex(for: $0.key) == nil }.map { name, word in
                (name, try PhonologicalForm(id: name, syllables: word))
            }
            let language = try Language(
                id: restricted ? Self.controlID : Self.baselineID, name: restricted ? "Final juncture control" : "Unrestricted baseline",
                phonologicalForms: Dictionary(uniqueKeysWithValues: stored), phonology: profile
            )
            return LanguageConfiguration.Entry(language: language, familyName: Self.familyName)
        }
        let flat = try LanguageConfiguration(entries: entries)
        return try flat.withFamilyHierarchy(
            families: [.init(id: Self.familyID, name: Self.familyName)],
            legacyGroups: [.init(familyName: Self.familyName, familyID: Self.familyID)]
        )
    }

    func finalContactViolation(syllable: Int) -> PhonotacticError {
        .init(syllableIndex: syllable, constituent: .coda, position: 0,
              reason: .forbiddenJuncture(declarationIndex: 0, left: .init(syllableIndex: syllable, constituent: .nucleus, position: 0)))
    }

    func forbiddenIndex(for name: String) -> Int? {
        switch name {
        case "tan": 0
        case "a-tan": 1
        default: nil
        }
    }

    func inspect(_ configuration: LanguageConfiguration) throws -> [String] {
        let ids = [Self.baselineID, Self.controlID]
        precondition(configuration.entries.map(\.language.id) == ids)
        guard let hierarchy = configuration.familyHierarchy else { preconditionFailure("Missing saved family hierarchy") }
        precondition(hierarchy.families == [.init(id: Self.familyID, name: Self.familyName)])
        precondition(hierarchy.legacyGroups == [.init(familyName: Self.familyName, familyID: Self.familyID)])
        precondition(hierarchy.directMembers(of: Self.familyID)?.map(\.language.id) == ids)

        return try configuration.languages.flatMap { language in
            let restricted = language.id == Self.controlID
            let inventory = language.phonology.phonemes
            switch (inventory["a"]?.kind, inventory["i"]?.kind, inventory["ai-diphthong"]?.kind) {
            case let (.vowel(a), .vowel(i), .vowel(diphthong)):
                precondition(a.subsequentQualities.isEmpty && i.subsequentQualities.isEmpty)
                precondition(diphthong.initialQuality == a.initialQuality && diphthong.subsequentQualities == [i.initialQuality])
            default:
                preconditionFailure("Missing distinct vowel inventory identities")
            }
            let accepted = { (name: String) in !restricted || forbiddenIndex(for: name) == nil }
            precondition(Set(language.phonologicalForms.keys) == Set(forms.keys.filter(accepted)), language.id)
            try forms.sorted { $0.key < $1.key }.forEach { id, word in
                do {
                    try language.phonology.validate(phonologicalWord: word)
                    precondition(accepted(id) && language.phonologicalForms[id]?.syllables == word, id)
                } catch let error as PhonotacticError {
                    guard restricted, let index = forbiddenIndex(for: id) else { throw error }
                    precondition(error == finalContactViolation(syllable: index), error.localizedDescription)
                    precondition(language.phonologicalForms[id] == nil)
                }
            }
            // The one-syllable fragment can occur before another syllable.
            try forms["tan"]![0].validate(in: language)

            return try searches.map { search in
                let legal = try language.phonology.syllabifications(of: search.ids).map(name(of:)).sorted()
                let preferred = try language.phonology.preferredSyllabifications(of: search.ids).map(name(of:)).sorted()
                precondition(legal == search.legal.filter(accepted), "Unexpected legal parses for \(language.id) \(search.ids): \(legal)")
                precondition(preferred == search.preferred.filter(accepted), "Unexpected preferences for \(language.id) \(search.ids): \(preferred)")
                return "\(language.id) \(search.ids.joined(separator: "+")) | legal \(legal) | preferred \(preferred)"
            }
        }
    }

    func jsonObject(_ bytes: Data) throws -> [String: Any] {
        guard let root = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              root["schemaVersion"] as? Int == 33, root["familyHierarchy"] != nil else {
            preconditionFailure("Expected schema 33 with an attached family")
        }
        return root
    }

    func name(of word: PhonologicalWord) -> String {
        guard let id = forms.first(where: { $0.value == word })?.key else { preconditionFailure("Unexpected discovered parse: \(word)") }
        return id
    }

    func phonology(restricted: Bool) throws -> Phonology {
        let a = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let i = Vowel.Quality(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let vowels = [("a", a, [Vowel.Quality]()), ("i", i, []), ("ai-diphthong", a, [i])].map { id, initial, trajectory in
            Phoneme(id: id, kind: .vowel(.init(initialQuality: initial, subsequentQualities: trajectory)),
                    phonation: .modal, nasality: .oral, quantity: .unmarked)
        }
        let stop = Consonant(manner: .stop, primaryPlace: .alveolar, airstream: .pulmonicEgressive, aspiration: .unspecified)
        let inventory = vowels + [
            Phoneme(id: "t", kind: .consonant(stop), phonation: .voiceless, nasality: .oral, quantity: .unmarked),
            Phoneme(id: "n", kind: .consonant(stop), phonation: .modal, nasality: .nasal, quantity: .unmarked)
        ]
        let contacts: [ForbiddenJuncture] = restricted
            ? [.init(kind: .nucleusCoda, left: .id("a"), right: .id("n"), scope: .wordFinal)] : []
        return try Phonology(
            phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }),
            syllablePatterns: [
                .onset: [[], [.id("t")], [.id("n")]],
                .nucleus: [[.id("a")], [.id("i")], [.id("a"), .id("i")], [.id("ai-diphthong")]],
                .coda: [[], [.id("n")]]
            ], syllabificationPreference: .maximalOnset, forbiddenJunctures: contacts
        )
    }
}
