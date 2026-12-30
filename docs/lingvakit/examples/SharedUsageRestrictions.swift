import LingvaKit

@main
struct SharedUsageRestrictions {
    static func main() throws {
        try demonstrateGermanAddress()
        try demonstrateJapanesePoliteness()
    }

    private static func demonstrateGermanAddress() throws {
        let local = try Fixture(id: "de-example", entries: [
            .init(id: "du", senses: [], forms: [.init(id: "du", phonologicalFormIDs: ["du"])]),
            .init(id: "ihr", senses: [], forms: [.init(id: "ihr", phonologicalFormIDs: ["ihr"])]),
            .init(id: "formal", senses: [], forms: [.init(id: "Sie", phonologicalFormIDs: ["Sie"])])
        ])
        let familiar = UsageRestriction(id: "familiar", languageID: local.language.id, requirements: [
            .init(.politeness(.addressee), allowedValues: ["familiar"])
        ])
        let revised = UsageRestriction(id: familiar.id, languageID: local.language.id, requirements: [
            .init(.politeness(.addressee), allowedValues: ["informal"])
        ])
        let polite = UsageRestriction(id: "polite", languageID: local.language.id, requirements: [
            .init(.politeness(.addressee), allowedValues: ["polite"])
        ])
        let links: [UsageRestriction.Link] = [
            .init(languageID: local.language.id, restrictionID: familiar.id, entryID: "du"),
            .init(languageID: local.language.id, restrictionID: familiar.id, entryID: "ihr", formID: "ihr"),
            .init(languageID: local.language.id, restrictionID: polite.id, entryID: "formal", formID: "Sie")
        ]
        let context = UsageContext(politeness: [.addressee: "familiar"])
        try ["du", "ihr"].forEach { pronoun in
            let sample = try local.reading(entry: pronoun, form: pronoun, whole: false)
            let before = try local.clauses.checkUsageRestriction(familiar.id, restrictions: [familiar, polite], links: links,
                                                                 for: "word", context: context, in: sample.reading)
            let after = try local.clauses.checkUsageRestriction(familiar.id, restrictions: [revised, polite], links: links,
                                                                for: "word", context: context, in: sample.reading)
            precondition(before.check.outcome == .fits && after.check.outcome == .conflicts && before.links == after.links)
            print("\(pronoun) uses the same familiar restriction. Revising its accepted label changes the check from fits to conflicts.")
        }
        let formal = try local.reading(entry: "formal", form: "Sie", whole: false)
        let politeContext = UsageContext(politeness: [.addressee: "polite"])
        let before = try local.clauses.checkUsageRestriction(polite.id, restrictions: [familiar, polite], links: links,
                                                             for: "word", context: politeContext, in: formal.reading)
        let after = try local.clauses.checkUsageRestriction(polite.id, restrictions: [revised, polite], links: links,
                                                            for: "word", context: politeContext, in: formal.reading)
        precondition(before == after && after.check.outcome == .fits && after.check.context.addresseeCount == nil)
        print("Sie still fits the separate polite restriction. The number addressed remains open.")
    }

    private static func demonstrateJapanesePoliteness() throws {
        let local = try Fixture(id: "ja-example", entries: [
            .init(id: "eat", senses: [.init(id: "eat", gloss: "eat")], forms: [.init(id: "食べます", phonologicalFormIDs: ["食べます"])]),
            .init(id: "eat-honorific", senses: [.init(id: "eat", gloss: "eat")],
                  forms: [.init(id: "召し上がります", phonologicalFormIDs: ["召し上がります"])])
        ])
        let listener = UsageRestriction(id: "listener-polite", languageID: local.language.id, requirements: [
            .init(.politeness(.addressee), allowedValues: ["polite"])
        ])
        let referent = UsageRestriction(id: "referent-honorific", languageID: local.language.id, requirements: [
            .init(.politeness(.referent), allowedValues: ["honorific"])
        ])
        let links: [UsageRestriction.Link] = [
            .init(languageID: local.language.id, restrictionID: listener.id, entryID: "eat", formID: "食べます"),
            .init(languageID: local.language.id, restrictionID: listener.id, entryID: "eat-honorific", formID: "召し上がります"),
            .init(languageID: local.language.id, restrictionID: referent.id, entryID: "eat-honorific")
        ]
        let sample = try local.reading(entry: "eat-honorific", form: "召し上がります", sense: "eat", whole: true)
        let context = UsageContext(participants: [.addressee: "guest", .referent: "guest"], politeness: [.addressee: "polite"])
        let listenerCheck = try local.clauses.checkUsageRestrictionWithCoverage(
            listener.id, restrictions: [listener, referent], links: links, for: "word", context: context,
            in: sample.reading, language: local.language, wholeForms: sample.claims
        )
        let referentCheck = try local.clauses.checkUsageRestrictionWithCoverage(
            referent.id, restrictions: [listener, referent], links: links, for: "word", context: context,
            in: sample.reading, language: local.language, wholeForms: sample.claims
        )
        precondition(listenerCheck.check.outcome == .fits && referentCheck.check.outcome == .insufficientInformation)
        precondition(referentCheck.check.participants[.addressee]?.id == referentCheck.check.participants[.referent]?.id)
        print("For 召し上がります, listener politeness fits and referent honorific evidence remains open for the same person.")
    }
}

private struct Fixture {
    let clauses: ClauseStructure
    let language: Language

    init(id: String, entries: [WordEntry]) throws {
        // Opaque segments keep the example focused on lexical usage and the supplied context.
        let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        let placeholder = Phoneme(id: "placeholder", kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral,
                                  quantity: .unmarked)
        let phonology = try Phonology(phonemes: [placeholder.id: placeholder])
        let ids = Set(entries.flatMap(\.forms).flatMap { $0.phonologicalFormIDs ?? [] })
        let forms = try ids.map { try PhonologicalForm(id: $0, syllables: [.init(nucleus: [placeholder.id], stress: .unannotated)]) }
        language = try Language(id: id, name: id, phonologicalForms: Dictionary(uniqueKeysWithValues: forms.map { ($0.id, $0) }),
                                phonology: phonology)
        let grammar = try Grammar(languageID: language.id, categories: [:], morphemes: [.init(id: "word-unit")])
        let words = try WordStructure(grammar: grammar, entries: entries)
        clauses = try ClauseStructure(words: words, relationIDs: [], roleIDs: [])
    }
}

private extension Fixture {
    func reading(
        entry: String, form: String, sense: String? = nil, whole: Bool
    ) throws -> (claims: [WordStructure.WholeFormCoverage], reading: ClauseReading) {
        let phrase = try PhonologicalPhrase(id: form, forms: [form], boundaries: [])
        let word = PreparedGrammaticalReading.Word.withLexicalReference(id: "word", reference: .init(entryID: entry, formID: form, senseID: sense))
        let reading = PreparedGrammaticalReading(id: form, languageID: language.id, phrase: phrase, words: [word], morphemes: whole ? [] : [
            .init(id: "word-material", morphemeID: "word-unit", grammaticalWordID: word.id, spans: [.init(wordIndex: 0, segments: 0..<1)])
        ])
        let clause = ClauseReading(grammarReading: reading, clauses: [.init(id: "clause", predicateWordID: word.id)],
                                   participants: [.init(id: "guest")], wordOrder: [word.id])
        let claims: [WordStructure.WholeFormCoverage] = whole ? [
            .init(grammaticalWordID: word.id, spokenPositions: [.init(readingID: reading.id, wordIndex: 0)])
        ] : []
        return (claims, clause)
    }
}
