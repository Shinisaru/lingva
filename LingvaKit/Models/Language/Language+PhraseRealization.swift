public extension Language {
    /// Realizes a complete phrase. Set openRight when subsequent words may continue the phrase.
    func realize(phrase: PhonologicalPhrase, openRight: Bool = false) throws -> [[SyllableRealization]] {
        let forms = try forms(in: phrase, openRight: openRight)
        let words = try evaluatedWords(forms, includingProsody: false)
        return phonology.phrasePhones(words, phrase: phrase, openRight: openRight)
    }

    /// Applies supplied grammatical choices before the phrase rules read the surface words.
    func realize(analyzedPhrase analysis: AnalyzedPhonologicalPhrase, openRight: Bool = false) throws -> [[SyllableRealization]] {
        let forms = try forms(in: analysis.phrase, openRight: openRight)
        let selections = try grammaticalSelections(for: analysis, forms: forms)
        let words = try evaluatedWords(forms, includingProsody: false, selections: selections)
        return phonology.phrasePhones(words, phrase: analysis.phrase, openRight: openRight)
    }

    func realize(phraseID: PhonologicalPhrase.ID, openRight: Bool = false) throws -> [[SyllableRealization]] {
        try realize(phrase: phrase(withID: phraseID), openRight: openRight)
    }

    func trace(phrase: PhonologicalPhrase, openRight: Bool = false) throws -> PhraseRealizationTrace {
        let forms = try forms(in: phrase, openRight: openRight)
        let words = try evaluatedWords(forms, includingProsody: true)
        return phraseTrace(phrase, forms: forms, evaluated: words, openRight: openRight)
    }

    func trace(phraseID: PhonologicalPhrase.ID, openRight: Bool = false) throws -> PhraseRealizationTrace {
        try trace(phrase: phrase(withID: phraseID), openRight: openRight)
    }

    func trace(analyzedPhrase analysis: AnalyzedPhonologicalPhrase, openRight: Bool = false) throws -> AnalyzedPhraseRealizationTrace {
        typealias Address = AnalyzedPhraseRealizationTrace.Address
        typealias Application = AnalyzedPhraseRealizationTrace.Application
        let forms = try forms(in: analysis.phrase, openRight: openRight)
        let selections = try grammaticalSelections(for: analysis, forms: forms)
        let words = try evaluatedWords(forms, includingProsody: true, selections: selections)
        let applications = words.enumerated().flatMap { wordIndex, word in
            word.grammaticalOutputs.keys.sorted().flatMap { segmentIndex -> [Application] in
                guard let selection = selections[wordIndex]?[segmentIndex],
                      let outputs = word.grammaticalOutputs[segmentIndex] else { return [] }
                let target = Address(wordIndex: wordIndex, segmentIndex: segmentIndex)
                let surface = outputs.map { Address(wordIndex: wordIndex, segmentIndex: $0) }
                return selection.rules.map { rule in
                    Application(ruleID: rule.id, targetInput: target, targetOutputs: surface,
                                targetOccurrence: selection.targetOccurrence, triggerInput: selection.triggerInput,
                                triggerOccurrence: selection.triggerOccurrence)
                }
            }
        }
        return AnalyzedPhraseRealizationTrace(analysis: analysis, applications: applications,
            phraseTrace: phraseTrace(analysis.phrase, forms: forms, evaluated: words, openRight: openRight))
    }

}

private extension Language {
    func evaluatedWords(
        _ forms: [PhonologicalForm], includingProsody: Bool, selections: [Int: [Int: GrammaticalSelection]] = [:]
    ) throws -> [EvaluatedWord] {
        try forms.enumerated().map { wordIndex, form in
            try phonology.alignedRealization(phonologicalWord: form.syllables, form: form, includingProsody: includingProsody,
                                            grammaticalPhones: selections[wordIndex, default: [:]].mapValues(\.output))
        }
    }

    func forms(in phrase: PhonologicalPhrase, openRight: Bool) throws -> [PhonologicalForm] {
        let forms: [PhonologicalForm]
        do {
            forms = try phrase.resolvedForms(in: phonologicalForms, profile: phonology.phrasePhonology, phonology: phonology)
        } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
            throw LanguageConfigurationError.invalidField(
                languageID: id, path: ["phonologicalPhrases", phrase.id] + path, reason: reason
            )
        }
        if openRight, let event = phrase.intonation.firstIndex(where: { $0.anchor.boundaryIndex == phrase.forms.count }) {
            throw LanguageConfigurationError.invalidField(
                languageID: id, path: ["phonologicalPhrases", phrase.id, "intonation", String(event), "anchor"],
                reason: "a boundary event at the right edge requires a complete phrase"
            )
        }
        if openRight, let analysis = phrase.toneAnalysis, !analysis.sandhiCycles.isEmpty {
            throw LanguageConfigurationError.invalidField(
                languageID: id, path: ["phonologicalPhrases", phrase.id, "toneAnalysis", "sandhiCycles"],
                reason: "cyclic tone sandhi requires a complete phrase"
            )
        }
        return forms
    }

    func grammaticalSelections(for analysis: AnalyzedPhonologicalPhrase, forms: [PhonologicalForm]) throws -> [Int: [Int: GrammaticalSelection]] {
        let owners = try analysis.segmentOwners(in: forms)
        if phonology.grammaticalRules.isEmpty { return [:] }
        let rules = Dictionary(grouping: phonology.grammaticalRules, by: \.precedingMorphemeID)
        let segments = forms.map { form in form.syllables.flatMap { $0.onset + $0.nucleus + $0.coda } }
        var matches: [GrammaticalRuleContext: GrammaticalRuleMatch?] = [:]
        func match(morphemeID: String, targetID: Phoneme.ID) -> GrammaticalRuleMatch? {
            let context = GrammaticalRuleContext(morphemeID: morphemeID, targetID: targetID)
            if let cached = matches[context] { return cached }
            let selected: GrammaticalRuleMatch?
            if let candidates = rules[morphemeID], let target = phonology.phonemes[targetID] {
                let matched = candidates.filter { $0.target.matches(target, classes: phonology.phonemeClasses) }
                selected = GrammaticalRuleMatch(rules: matched)
            } else {
                selected = nil
            }
            matches.updateValue(selected, forKey: context)
            return selected
        }

        return analysis.morphemes.enumerated().reduce(into: [:]) { selections, row in
            guard let span = row.element.spans.first else { return }
            let word = span.wordIndex
            let index = span.segments.lowerBound
            let previous: AnalyzedPhraseRealizationTrace.Address
            if index > 0 {
                previous = .init(wordIndex: word, segmentIndex: index - 1)
            } else {
                guard word > 0, analysis.phrase.boundaries[word - 1] == .word,
                      let last = owners[word - 1].indices.last else { return }
                previous = .init(wordIndex: word - 1, segmentIndex: last)
            }
            let trigger = owners[previous.wordIndex][previous.segmentIndex]
            let morpheme = analysis.morphemes[trigger]
            guard let matched = match(morphemeID: morpheme.morphemeID, targetID: segments[word][index]) else { return }
            selections[word, default: [:]][index] = GrammaticalSelection(output: matched.output, rules: matched.rules, targetOccurrence: row.offset,
                                                                         triggerInput: previous, triggerOccurrence: trigger)
        }
    }

    func phrase(withID id: PhonologicalPhrase.ID) throws -> PhonologicalPhrase {
        guard let phrase = phonologicalPhrases[id] else { throw UnknownPhraseError(phraseID: id) }
        return phrase
    }

    func phraseTrace(
        _ phrase: PhonologicalPhrase, forms: [PhonologicalForm], evaluated: [EvaluatedWord], openRight: Bool
    ) -> PhraseRealizationTrace {
        let words = evaluated.map(\.trace)
        let syllables = phonology.phrasePhones(evaluated, phrase: phrase, openRight: openRight)
        let prosody = PhraseProsody(phrase: phrase, forms: forms, wordTraces: words, profile: phonology.phrasePhonology, openRight: openRight)
        return PhraseRealizationTrace(phrase: phrase, prosody: prosody, syllables: syllables, wordTraces: words, openRight: openRight)
    }
}

private struct GrammaticalRuleContext: Hashable {
    let morphemeID: String
    let targetID: Phoneme.ID
}

private struct GrammaticalRuleMatch {
    let output: PhoneRealization
    let rules: [GrammaticalPhoneRule]

    init?(rules: [GrammaticalPhoneRule]) {
        let phones = Set(rules.map(\.output)).sorted { $0.id < $1.id }
        guard let first = phones.first else { return nil }
        output = phones.count == 1 ? .realized(first) : .ambiguous(phones)
        self.rules = rules
    }
}

private struct GrammaticalSelection {
    let output: PhoneRealization
    let rules: [GrammaticalPhoneRule]
    let targetOccurrence: Int
    let triggerInput: AnalyzedPhraseRealizationTrace.Address
    let triggerOccurrence: Int
}
