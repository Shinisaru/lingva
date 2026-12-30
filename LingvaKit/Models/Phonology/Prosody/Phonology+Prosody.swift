public extension Phonology {
    /// Derives stress and any configured binary feet. A preserved lexical primary anchors the feet.
    func analyzingStress(in word: PhonologicalWord, lexicalStress: LexicalStressPolicy) throws -> WordStressAnalysis {
        try validate(phonologicalWord: word)
        guard let rule = primaryStressRule else { throw ProsodyError.missingPrimaryStressRule }

        let supplied = lexicalStress == .preserve ? word.indices.filter { word[$0].stress == .primary } : []
        if supplied.count > 1 { throw ProsodyError.multiplePrimaryStresses(first: supplied[0], second: supplied[1]) }
        let primary = try supplied.first ?? primaryIndex(in: word, rule: rule)
        let selected = word[primary].stress
        if lexicalStress == .preserve && (selected == .secondary || selected == .unstressed) {
            throw ProsodyError.conflictingLexicalStress(syllableIndex: primary, stress: selected)
        }

        // A left-headed foot starts on the primary and every second syllable to its left.
        // A final primary can anchor the pattern without forming a binary foot itself.
        let heads = alternatingSecondaryStress ? Array(stride(from: primary, through: 0, by: -2)) : []
        let feet = heads.reversed().compactMap { head -> WordStressAnalysis.Foot? in
            if head == word.count - 1 { return nil }
            return .init(syllables: head..<(head + 2))
        }
        let secondary = Set(heads.dropFirst())
        let assigned = try word.enumerated().map { index, syllable in
            let stress: Syllable.Stress
            if index == primary { stress = .primary }
            else if lexicalStress == .preserve && syllable.stress != .unannotated { stress = syllable.stress }
            else if secondary.contains(index) { stress = .secondary }
            else { stress = .unstressed }
            return try Syllable(coda: syllable.coda, nucleus: syllable.nucleus, onset: syllable.onset, stress: stress)
        }
        return .init(feet: feet, word: assigned)
    }

    /// Returns an annotated copy. A preserved lexical primary overrides the regular assignment.
    func assigningStress(to word: PhonologicalWord, lexicalStress: LexicalStressPolicy) throws -> PhonologicalWord {
        try analyzingStress(in: word, lexicalStress: lexicalStress).word
    }

    /// Derives the mora occurrences of one syllable from the variety's explicit moraic analysis.
    func moras(in word: PhonologicalWord, at syllableIndex: Int) throws -> [Mora] {
        try validate(phonologicalWord: word)
        if !word.indices.contains(syllableIndex) { throw ProsodyError.syllableIndexOutOfRange(syllableIndex) }
        return try moras(in: word[syllableIndex], at: syllableIndex)
    }

    func weight(of syllable: Syllable) throws -> Syllable.Weight {
        try validate(fragment: syllable)
        return try weight(ofValidated: syllable, at: 0)
    }
}

extension Phonology {
    /// The caller has validated the complete word and supplied the addressed syllable.
    func moras(in syllable: Syllable, at syllableIndex: Int) throws -> [Mora] {
        guard let analysis = moraicAnalysis else { throw ProsodyError.missingMoraicAnalysis }
        var result: [Mora] = []
        try (0..<(syllable.nucleus.count + syllable.coda.count)).forEach { offset in
            let bearer = try analysis.contribution(in: syllable, at: syllableIndex, rimeOffset: offset)
            (0..<bearer.count).forEach { _ in
                let address = MoraAddress(syllableIndex: syllableIndex, moraIndex: result.count)
                result.append(Mora(address: address, constituent: bearer.constituent, position: bearer.position))
            }
        }
        return result
    }
}

private extension Phonology {
    struct UnmarkedVowel {
        let id: Phoneme.ID
        let position: Int
    }

    enum WeightEvidence {
        case heavy
        case light
        case unmarkedVowels([UnmarkedVowel])
    }

    func primaryIndex(in word: PhonologicalWord, rule: PrimaryStressRule) throws -> Int {
        func index(from edge: PrimaryStressRule.Edge, at offset: Int) -> Int {
            switch edge {
            case .end: word.count - 1 - offset
            case .start: offset
            }
        }
        switch rule {
        case let .fixed(edge, offset):
            return index(from: edge, at: min(offset, word.count - 1))
        case .initial: return 0
        case let .initialIfHeavyOtherwiseSecond(allowFinal):
            if word.count == 1 || (word.count == 2 && !allowFinal) { return 0 }
            return try weight(ofValidated: word[0], at: 0) == .heavy ? 0 : 1
        case let .weightSensitive(edge, window, fallbackOffset, _):
            let fallback = index(from: edge, at: min(fallbackOffset, word.count - 1))
            let count = min(window, word.count)
            var unknownFallback: (ids: Set<Phoneme.ID>, error: ProsodyError)?
            let selected = try (0..<count).first { offset in
                let candidate = index(from: edge, at: offset)
                // Weight cannot change the result at the last candidate when it is also the fallback.
                if candidate == fallback && offset == count - 1 { return true }
                switch try weightEvidence(of: word[candidate]) {
                case .heavy:
                    if let unknownFallback { throw unknownFallback.error }
                    return true
                case .light:
                    return false
                case let .unmarkedVowels(vowels):
                    // Continuing past the fallback assumes all of its unmarked vowels are short.
                    // Those inventory quantities also constrain every later occurrence.
                    guard let vowel = vowels.first(where: { unknownFallback?.ids.contains($0.id) != true }) else { return false }
                    let error = ProsodyError.indeterminateVowelQuantity(
                        phonemeID: vowel.id, syllableIndex: candidate, position: vowel.position
                    )
                    if candidate != fallback { throw unknownFallback?.error ?? error }
                    unknownFallback = (Set(vowels.map(\.id)), error)
                    return false
                }
            }
            return selected.map { index(from: edge, at: $0) } ?? fallback
        }
    }

    func weight(ofValidated syllable: Syllable, at syllableIndex: Int) throws -> Syllable.Weight {
        switch try weightEvidence(of: syllable) {
        case .heavy: return .heavy
        case .light: return .light
        case let .unmarkedVowels(vowels):
            let first = vowels[0]
            throw ProsodyError.indeterminateVowelQuantity(phonemeID: first.id, syllableIndex: syllableIndex, position: first.position)
        }
    }

    func weightEvidence(of syllable: Syllable) throws -> WeightEvidence {
        if let weight = primaryStressRule?.weight {
            if let matches = weight.codaMatches, syllable.coda.lazy.compactMap({ phonemes[$0] }).contains(where: { member in
                matches.contains { $0.matches(member, classes: phonemeClasses) }
            }) {
                return .heavy
            }
            switch weight {
            case .matchingCoda: return .light
            case .longVowel, .longVowelOrMatchingCoda: break
            }
        } else {
            guard let criterion = weightCriterion else { throw ProsodyError.missingWeightCriterion }
            if criterion == .longVowelOrCoda && !syllable.coda.isEmpty { return .heavy }
        }
        // A known long vowel establishes the weight even if another member has unspecified quantity.
        let vowels = syllable.nucleus.enumerated().compactMap { position, id -> (Int, Phoneme)? in
            guard let phoneme = phonemes[id] else { return nil }
            switch phoneme.kind {
            case .vowel: return (position, phoneme)
            case .consonant: return nil
            }
        }
        if vowels.contains(where: { $0.1.quantity == .long || $0.1.quantity == .overlong }) { return .heavy }
        let unmarked = vowels.compactMap { position, vowel -> UnmarkedVowel? in
            vowel.quantity == .unmarked ? .init(id: vowel.id, position: position) : nil
        }
        return unmarked.isEmpty ? .light : .unmarkedVowels(unmarked)
    }
}

public extension Syllable {
    enum Weight { case heavy, light }
}
