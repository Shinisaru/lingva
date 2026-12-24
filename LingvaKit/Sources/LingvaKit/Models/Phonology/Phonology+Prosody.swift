public extension Phonology {
    /// Returns an annotated copy. A preserved lexical primary overrides the regular assignment.
    func assigningStress(to word: PhonologicalWord, lexicalStress: LexicalStressPolicy) throws -> PhonologicalWord {
        try validate(phonologicalWord: word)
        guard let rule = primaryStressRule else { throw ProsodyError.missingPrimaryStressRule }

        let supplied = lexicalStress == .preserve ? word.indices.filter { word[$0].stress == .primary } : []
        if supplied.count > 1 { throw ProsodyError.multiplePrimaryStresses(first: supplied[0], second: supplied[1]) }
        let primary = try supplied.first ?? primaryIndex(in: word, rule: rule)
        let selected = word[primary].stress
        if lexicalStress == .preserve && (selected == .secondary || selected == .unstressed) {
            throw ProsodyError.conflictingLexicalStress(syllableIndex: primary, stress: selected)
        }
        return try word.enumerated().map { index, syllable in
            let stress: Syllable.Stress
            if index == primary { stress = .primary }
            else if lexicalStress == .preserve && syllable.stress == .secondary { stress = .secondary }
            else { stress = .unstressed }
            return try Syllable(coda: syllable.coda, nucleus: syllable.nucleus, onset: syllable.onset, stress: stress)
        }
    }

    /// Derives the mora occurrences of one syllable from the variety's explicit moraic analysis.
    func moras(in word: PhonologicalWord, at syllableIndex: Int) throws -> [Mora] {
        try validate(phonologicalWord: word)
        if !word.indices.contains(syllableIndex) { throw ProsodyError.syllableIndexOutOfRange(syllableIndex) }
        return try moras(in: word[syllableIndex], at: syllableIndex)
    }

    func weight(of syllable: Syllable) throws -> Syllable.Weight {
        try validate(phonologicalWord: [syllable])
        return try weight(ofValidated: syllable, at: 0)
    }
}

extension Phonology {
    /// The caller has validated the complete word and supplied the addressed syllable.
    func moras(in syllable: Syllable, at syllableIndex: Int) throws -> [Mora] {
        guard let analysis = moraicAnalysis else { throw ProsodyError.missingMoraicAnalysis }
        var result: [Mora] = []
        func append(_ constituent: Syllable.Constituent, at position: Int) {
            let address = MoraAddress(syllableIndex: syllableIndex, moraIndex: result.count)
            result.append(Mora(address: address, constituent: constituent, position: position))
        }
        try syllable.nucleus.enumerated().forEach { position, id in
            guard let count = analysis.nucleusMoras[id] else {
                throw ProsodyError.missingMoraCount(phonemeID: id, syllableIndex: syllableIndex, position: position)
            }
            (0..<count.rawValue).forEach { _ in append(.nucleus, at: position) }
        }
        syllable.coda.enumerated().forEach { position, id in
            if analysis.moraicCodas.contains(id) { append(.coda, at: position) }
        }
        return result
    }
}

private extension Phonology {
    func primaryIndex(in word: PhonologicalWord, rule: PrimaryStressRule) throws -> Int {
        switch rule {
        case .initial: return 0
        case let .initialIfHeavyOtherwiseSecond(allowFinal):
            if word.count == 1 || (word.count == 2 && !allowFinal) { return 0 }
            return try weight(ofValidated: word[0], at: 0) == .heavy ? 0 : 1
        }
    }

    func weight(ofValidated syllable: Syllable, at syllableIndex: Int) throws -> Syllable.Weight {
        guard let criterion = weightCriterion else { throw ProsodyError.missingWeightCriterion }
        if criterion == .longVowelOrCoda && !syllable.coda.isEmpty { return .heavy }
        // A known long vowel establishes the weight even if another member has unspecified quantity.
        let vowels = syllable.nucleus.enumerated().compactMap { position, id -> (Int, Phoneme)? in
            guard let phoneme = phonemes[id] else { return nil }
            switch phoneme.kind {
            case .vowel: return (position, phoneme)
            case .consonant: return nil
            }
        }
        if vowels.contains(where: { $0.1.quantity == .long || $0.1.quantity == .overlong }) { return .heavy }
        if let (position, vowel) = vowels.first(where: { $0.1.quantity == .unmarked }) {
            throw ProsodyError.indeterminateVowelQuantity(phonemeID: vowel.id, syllableIndex: syllableIndex, position: position)
        }
        return .light
    }
}

public extension Syllable {
    enum Weight { case heavy, light }
}
