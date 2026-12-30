import LingvaKit

@main
struct DictionaryLookupExample {
    static func main() throws {
        let language = try makeLanguage()
        let uses = ["base", "past", "participle"]
        let read = WordEntry.withParadigm(id: "read", senses: [
            .init(id: "text", gloss: "understand written text"), .init(id: "interpret", gloss: "interpret a sign")
        ], forms: [
            .init(id: "base", phonologicalFormIDs: ["riːd"]), .init(id: "shared", phonologicalFormIDs: ["rɛd"])
        ], cells: uses.map { use in
            .init(id: use, values: ["use": use], formIDs: [use == "base" ? "base" : "shared"])
        })
        let write = WordEntry(id: "write", senses: [.init(id: "compose", gloss: "compose text")],
                              forms: [.init(id: "wrote", phonologicalFormIDs: ["wrote"])])
        let writer = WordEntry(id: "writer", senses: [.init(id: "person", gloss: "someone who writes")], forms: [])
        let grammar = try Grammar(languageID: language.id, categories: ["use": Set(uses)], morphemes: [.init(id: "stem")])
        let words = try WordStructure(grammar: grammar, entries: [read, write, writer]).replacingDerivations([
            .init(baseEntryID: write.id, derivedEntryID: writer.id)
        ])
        let readings = try uses.map { use in
            try makeReading(use, formID: use == "base" ? "riːd" : "rɛd", languageID: language.id,
                            reference: .selectingCell(entryID: read.id, cellID: use, formID: use == "base" ? "base" : "shared",
                                                      senseID: use == "base" ? "text" : nil))
        } + [try makeReading("wrote", formID: "wrote", languageID: language.id,
                             reference: .init(entryID: write.id, formID: "wrote", senseID: "compose"))]
        let system = WritingSystem(id: "latin", spellings: [.init(id: "read", text: "read"), .init(id: "wrote", text: "wrote")])
        let links = readings.map { reading in
            WritingDescription.Link(id: "spell-\(reading.id)", systemID: system.id, spellingID: reading.id == "wrote" ? "wrote" : "read",
                                    grammaticalReadingID: reading.id)
        }
        let writing = try WritingDescription(language: language, words: words, systems: [system], readings: readings, links: links)
        let description = try LanguageDescription(language: language, words: words, readings: readings, writing: writing)

        let spelled = description.lookupDictionarySpelling("read", in: "latin").flatMap(\.links).compactMap(\.reading)
        let spoken = description.lookupDictionarySpeech(["rɛd"])
        precondition(spelled.map(\.reading.id) == uses)
        precondition(spoken.readings.map(\.reading.id) == ["past", "participle"])
        precondition(spelled.first?.uses.first?.senses == .selected(read.senses[0]))
        precondition(spoken.readings.first?.uses.first?.senses == .candidates(read.senses))

        guard let writeResult = description.inspectDictionaryEntry(write.id),
              let writerResult = description.inspectDictionaryEntry(writer.id) else {
            preconditionFailure("Expected both entries")
        }
        precondition(writeResult.directDerivatives.map(\.id) == [writer.id])
        precondition(writeResult.spellings.flatMap(\.links).map(\.scope) == [.form])
        precondition(writeResult.uses.first?.form?.id == "wrote")
        precondition(writerResult.directBase?.id == write.id && writerResult.uses.isEmpty)

        print("Spelling read: \(spelled.map(\.reading.id).joined(separator: ", ")).")
        print("Spoken /rɛd/: \(spoken.readings.map(\.reading.id).joined(separator: ", ")).")
        print("The base reading selects a sense. Past and participle leave the recorded senses as candidates.")
        print("WRITE has the form spelling wrote, and WRITER is its recorded direct derivative.")
    }

    private static func consonant(
        _ id: String, manner: Consonant.MannerOfArticulation, place: Consonant.PlaceOfArticulation,
        phonation: Phoneme.Phonation = .modal
    ) -> Phoneme {
        .init(id: id, kind: .consonant(.init(
            manner: manner, primaryPlace: place, airstream: .pulmonicEgressive, aspiration: .unspecified
        )), phonation: phonation, nasality: .oral, quantity: .unmarked)
    }

    private static func makeLanguage() throws -> Language {
        let inventory = [
            consonant("r", manner: .approximant, place: .postalveolar),
            consonant("d", manner: .stop, place: .alveolar),
            consonant("t", manner: .stop, place: .alveolar, phonation: .voiceless),
            vowel("iː", initial: .init(height: .close, backness: .front, rounding: .unrounded, tongueRoot: .unmarked), quantity: .long),
            vowel("ɛ", initial: .init(height: .openMid, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)),
            vowel("oʊ", initial: .init(height: .closeMid, backness: .back, rounding: .rounded, tongueRoot: .unmarked),
                  endpoints: [.init(height: .nearClose, backness: .nearBack, rounding: .rounded, tongueRoot: .unmarked)])
        ]
        let phonology = try Phonology(phonemes: Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) }))
        let forms = try [("riːd", "iː", "d"), ("rɛd", "ɛ", "d"), ("wrote", "oʊ", "t")].map { id, vowel, coda in
            (id, try PhonologicalForm(id: id, syllables: [.init(coda: [coda], nucleus: [vowel], onset: ["r"], stress: .primary)]))
        }
        return try Language(id: "en-dictionary", name: "English dictionary examples",
                            phonologicalForms: Dictionary(uniqueKeysWithValues: forms), phonology: phonology)
    }

    private static func makeReading(
        _ id: String, formID: String, languageID: String, reference: PreparedGrammaticalReading.Word.LexicalReference
    ) throws -> PreparedGrammaticalReading {
        let phrase = try PhonologicalPhrase(id: "speech-\(id)", forms: [formID], boundaries: [])
        return .init(id: id, languageID: languageID, phrase: phrase, words: [.withLexicalReference(id: "word", reference: reference)],
                     morphemes: [.init(id: "stem-use", morphemeID: "stem", grammaticalWordID: "word",
                                       spans: [.init(wordIndex: 0, segments: 0..<3)])])
    }

    private static func vowel(
        _ id: String, initial: Vowel.Quality, endpoints: [Vowel.Quality] = [], quantity: Phoneme.SegmentalQuantity = .unmarked
    ) -> Phoneme {
        .init(id: id, kind: .vowel(.init(initialQuality: initial, subsequentQualities: endpoints)),
              phonation: .modal, nasality: .oral, quantity: quantity)
    }
}
