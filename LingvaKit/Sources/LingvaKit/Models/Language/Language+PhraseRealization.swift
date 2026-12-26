public extension Language {
    /// Realizes a complete phrase. Set openRight when subsequent words may continue the phrase.
    func realize(phrase: PhonologicalPhrase, openRight: Bool = false) throws -> [[SyllableRealization]] {
        let forms = try forms(in: phrase, openRight: openRight)
        let words = try forms.map { try phonology.alignedRealization(phonologicalWord: $0.syllables, form: $0, includingProsody: false) }
        return phonology.phrasePhones(words, boundaries: phrase.boundaries, openRight: openRight)
    }

    func realize(phraseID: PhonologicalPhrase.ID, openRight: Bool = false) throws -> [[SyllableRealization]] {
        try realize(phrase: phrase(withID: phraseID), openRight: openRight)
    }

    func trace(phrase: PhonologicalPhrase, openRight: Bool = false) throws -> PhraseRealizationTrace {
        let forms = try forms(in: phrase, openRight: openRight)
        let evaluated = try forms.map { try phonology.alignedRealization(phonologicalWord: $0.syllables, form: $0, includingProsody: true) }
        let words = evaluated.map(\.trace)
        let syllables = phonology.phrasePhones(evaluated, boundaries: phrase.boundaries, openRight: openRight)
        let prosody = PhraseProsody(phrase: phrase, forms: forms, wordTraces: words, profile: phonology.phrasePhonology, openRight: openRight)
        return PhraseRealizationTrace(phrase: phrase, prosody: prosody, syllables: syllables, wordTraces: words, openRight: openRight)
    }

    func trace(phraseID: PhonologicalPhrase.ID, openRight: Bool = false) throws -> PhraseRealizationTrace {
        try trace(phrase: phrase(withID: phraseID), openRight: openRight)
    }
}

private extension Language {
    func forms(in phrase: PhonologicalPhrase, openRight: Bool) throws -> [PhonologicalForm] {
        let forms: [PhonologicalForm]
        do {
            forms = try phrase.resolvedForms(in: phonologicalForms, profile: phonology.phrasePhonology)
        } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
            throw LanguageConfigurationError.invalidField(
                languageID: id, path: ["phonologicalPhrases", phrase.id] + path, reason: reason
            )
        }
        if openRight, let event = phrase.intonation.firstIndex(where: { $0.anchor == .boundary(phrase.forms.count) }) {
            throw LanguageConfigurationError.invalidField(
                languageID: id, path: ["phonologicalPhrases", phrase.id, "intonation", String(event), "anchor"],
                reason: "a boundary event at the right edge requires a complete phrase"
            )
        }
        return forms
    }

    func phrase(withID id: PhonologicalPhrase.ID) throws -> PhonologicalPhrase {
        guard let phrase = phonologicalPhrases[id] else { throw UnknownPhraseError(phraseID: id) }
        return phrase
    }
}
