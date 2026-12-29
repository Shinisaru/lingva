import LingvaKit

@main
struct SpellingAlignmentExample {
    static func main() throws {
        let language = try makeLanguage()
        let units = ["sh", "s", "h", "i", "p", "k", "n", "e"].map { WritingSystem.Unit(id: $0, text: $0) }
        let system = WritingSystem(id: "latin", units: units, spellings: [
            .init(id: "ship-grouped", text: "ship", unitIDs: ["sh", "i", "p"]),
            .init(id: "ship-letters", text: "ship", unitIDs: ["s", "h", "i", "p"]),
            .init(id: "knee", text: "knee", unitIDs: ["k", "n", "e", "e"])
        ])
        let writing = try WritingDescription(language: language, systems: [system], links: [
            .init(id: "grouped", systemID: system.id, spellingID: "ship-grouped", spokenFormIDs: ["ship"]),
            .init(id: "letters", systemID: system.id, spellingID: "ship-letters", spokenFormIDs: ["ship"]),
            .init(id: "knee", systemID: system.id, spellingID: "knee", spokenFormIDs: ["knee"])
        ])

        try [("grouped", [0]), ("letters", [0, 1])].forEach { linkID, positions in
            try writing.validateAlignment(.init(languageID: language.id, linkID: linkID, groups: [
                .init(unitPositions: positions, target: .segments([.init(linkID: linkID, formIndex: 0, segments: 0..<1)]))
            ]), in: language)
        }
        let knee = WritingDescription.SpellingAlignment(languageID: language.id, linkID: "knee", groups: [
            .init(unitPositions: [0], target: .silent),
            .init(unitPositions: [2, 3], target: .segments([.init(linkID: "knee", formIndex: 0, segments: 1..<2)]))
        ])
        try writing.validateAlignment(knee, in: language)

        precondition(writing.spellings(matching: "ship", in: system.id).count == 2)
        precondition(knee.groups.first { $0.unitPositions.contains(0) }?.target == .silent)
        precondition(!knee.groups.contains { $0.unitPositions.contains(1) })
        print("In ship, either one sh unit or the two positions s and h can correspond to /ʃ/.")
        print("In knee, k is explicitly silent, n is unaligned, and both e positions correspond together to /iː/.")
    }
}

private func consonant(
    _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation,
    nasality: Phoneme.Nasality = .oral, phonation: Phoneme.Phonation = .voiceless
) -> Phoneme {
    .init(id: id, kind: .consonant(.init(
        manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unspecified
    )), phonation: phonation, nasality: nasality, quantity: .unmarked)
}

private func makeLanguage() throws -> Language {
    let inventory = [
        consonant("ʃ", manner: .fricative, place: .postalveolar),
        consonant("p", manner: .stop, place: .bilabial),
        consonant("n", manner: .stop, place: .alveolar, nasality: .nasal, phonation: .modal),
        vowel("ɪ", height: .nearClose, backness: .nearFront),
        vowel("iː", height: .close, backness: .front, quantity: .long)
    ]
    let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
    let ship = try PhonologicalForm(id: "ship", syllables: [.init(coda: ["p"], nucleus: ["ɪ"], onset: ["ʃ"], stress: .primary)])
    let knee = try PhonologicalForm(id: "knee", syllables: [.init(nucleus: ["iː"], onset: ["n"], stress: .primary)])
    return try Language(id: "en-alignment", name: "English spelling examples", phonologicalForms: [ship.id: ship, knee.id: knee],
                        phonology: phonology)
}

private func vowel(
    _ id: String, height: Vowel.Height, backness: Vowel.Backness, quantity: Phoneme.SegmentalQuantity = .unmarked
) -> Phoneme {
    .init(id: id, kind: .vowel(.init(initialQuality: .init(height: height, backness: backness, rounding: .unrounded,
                                                        tongueRoot: .unmarked))),
          phonation: .modal, nasality: .oral, quantity: quantity)
}
