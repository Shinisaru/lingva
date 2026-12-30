extension Dictionary where Key == Syllable.Constituent, Value == Set<[Phoneme.Match]> {
    var patternsForEncoding: [String: [[Phoneme.Match]]] {
        Dictionary<String, [[Phoneme.Match]]>(uniqueKeysWithValues: map { constituent, alternatives in
            let ordered = alternatives.sorted { left, right in
                left.lexicographicallyPrecedes(right) { $0.sortKey < $1.sortKey }
            }
            return (constituent.rawValue, ordered)
        })
    }

    func validateDeclarations(phonemes: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass]) throws {
        try forEach { constituent, alternatives in
            if alternatives.isEmpty { throw LanguageConfigurationError.emptySyllablePatternList(constituent: constituent) }
            try alternatives.forEach { pattern in
                if let failure = pattern.declarationError(for: constituent, phonemes: phonemes, classes: classes) {
                    throw failure.error
                }
            }
        }
    }
}

extension KeyedDecodingContainer {
    func decodeSyllablePatterns(
        forKey key: Key, phonemes: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass]
    ) throws -> [Syllable.Constituent: Set<[Phoneme.Match]>] {
        let groups = try nestedContainer(keyedBy: FieldName.self, forKey: key)
        return try groups.allKeys.reduce(into: [:]) { patterns, field in
            guard let constituent = Syllable.Constituent(rawValue: field.stringValue) else {
                throw DecodingError.dataCorruptedError(
                    forKey: field, in: groups, debugDescription: "unknown syllable constituent `\(field.stringValue)`"
                )
            }
            let alternatives = try groups.decodeUniqueSet(
                of: [Phoneme.Match].self, forKey: field, duplicateDescription: "duplicate \(constituent.rawValue) pattern"
            ) { item in
                let pattern = try [Phoneme.Match](from: item)
                if let failure = pattern.declarationError(for: constituent, phonemes: phonemes, classes: classes) {
                    throw DecodingError.dataCorrupted(.init(codingPath: item.codingPath + failure.path, debugDescription: failure.error.message))
                }
                return pattern
            }
            if alternatives.isEmpty {
                throw DecodingError.dataCorruptedError(
                    forKey: field, in: groups, debugDescription: LanguageConfigurationError.emptySyllablePatternList(constituent: constituent).message
                )
            }
            patterns[constituent] = alternatives
        }
    }
}

extension Array where Element == Phoneme.Match {
    func matchedPrefixLength(in segments: ArraySlice<Phoneme>, classes: [PhonemeClass.ID: PhonemeClass]) -> Int {
        let length = Swift.min(count, segments.count)
        return (0..<length).first { !self[$0].matches(segments[segments.startIndex + $0], classes: classes) } ?? length
    }
}

private extension Array where Element == Phoneme.Match {
    func declarationError(
        for constituent: Syllable.Constituent, phonemes: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass]
    ) -> (error: LanguageConfigurationError, path: [CodingKey])? {
        if constituent == .nucleus && isEmpty { return (.emptyNucleusPattern, []) }
        return enumerated().lazy.compactMap { index, slot -> (LanguageConfigurationError, [CodingKey])? in
            let error: LanguageConfigurationError
            switch slot {
            case let .id(id) where phonemes[id] == nil: error = .unknownPatternPhoneme(id: id)
            case let .memberOf(id) where classes[id] == nil: error = .unknownPatternClass(id: id)
            case .id, .memberOf, .feature: return nil
            }
            return (error, [FieldName(intValue: index), FieldName(stringValue: "value")])
        }.first
    }
}
