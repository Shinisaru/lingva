extension WritingDescription {
    struct SpellingSystemEvidence {
        let unitIndicesBySpellingID: [String: Range<Int>]
        let unitTexts: Set<String>

        init(_ system: WritingSystem) {
            unitIndicesBySpellingID = Dictionary(uniqueKeysWithValues: system.spellings.compactMap { spelling in
                spelling.unitIDs.map { (spelling.id, $0.indices) }
            })
            unitTexts = Set(system.units.map(\.text))
        }
    }

    static func checkedConventionPositions(_ positions: [Int], in indices: Range<Int>) throws -> [Int] {
        let path = ["unitPositions"]
        if positions.isEmpty {
            throw ValidationError(path: path, reason: "a convention check requires a written position group")
        }
        let unique = try positions.enumerated().reduce(into: Set<Int>()) { seen, row in
            let field = path + [String(row.offset)]
            if !indices.contains(row.element) {
                throw ValidationError(path: field, reason: "position is outside the written unit sequence")
            }
            if !seen.insert(row.element).inserted {
                throw ValidationError(path: field, reason: "repeated written position")
            }
        }
        return unique.sorted()
    }

    static func validateSpellingContext(_ context: SpellingConvention.Context) throws {
        if context.entryID == "" {
            throw ValidationError(path: ["context", "entryID"], reason: "empty entry ID")
        }
        try context.features.sorted(by: { $0.key < $1.key }).forEach { key, value in
            if key.isEmpty || value == .specified("") {
                throw ValidationError(path: ["context", "features", key], reason: "a feature requires nonempty category and value IDs")
            }
        }
    }

    static func validateSpellingConvention(
        _ convention: SpellingConvention, languageID: Language.ID, systems: [WritingSystem], links: [Link],
        in language: Language, reading: PreparedGrammaticalReading? = nil,
        registeredReadings: [String: PreparedGrammaticalReading]? = nil
    ) throws {
        let system = systems.first { $0.id == convention.systemID }.map(SpellingSystemEvidence.init)
        let linksByID = Dictionary(uniqueKeysWithValues: links.map { ($0.id, $0) })
        try validateSpellingConvention(convention, languageID: languageID, system: system, linkForID: { linksByID[$0] },
                                       in: language, reading: reading, registeredReadings: registeredReadings, at: ["convention"])
    }

    static func validateSpellingConvention(
        _ convention: SpellingConvention, languageID: Language.ID, system: SpellingSystemEvidence?, linkForID: (String) -> Link?,
        in language: Language, reading: PreparedGrammaticalReading? = nil,
        registeredReadings: [String: PreparedGrammaticalReading]?, at path: [String]
    ) throws {
        if convention.id.isEmpty {
            throw ValidationError(path: path + ["id"], reason: "empty convention ID")
        }
        if convention.languageID != languageID || language.id != languageID {
            throw ValidationError(path: path + ["languageID"], reason: "convention, writing and speech must belong to the same variety")
        }
        guard let system else {
            throw ValidationError(path: path + ["systemID"], reason: "unknown writing system")
        }
        if let entryIDs = convention.entryIDs, entryIDs.isEmpty || entryIDs.contains("") {
            throw ValidationError(path: path + ["entryIDs"], reason: "an entry restriction requires nonempty entry IDs")
        }
        try convention.conditions.sorted(by: { $0.key < $1.key }).forEach { key, value in
            if key.isEmpty || value.isEmpty {
                throw ValidationError(path: path + ["conditions", key], reason: "a condition requires nonempty category and value IDs")
            }
        }
        try Self.validateConventionAlternatives(convention.alternatives, unitTexts: system.unitTexts, in: language, at: path + ["alternatives"])
        try validateConventionExceptions(convention, system: system, linkForID: linkForID,
                                         in: language, reading: reading, registeredReadings: registeredReadings, at: path + ["exceptions"])
    }

    static func withConventionAlignmentDiagnostics(_ operation: () throws -> Void) throws {
        do {
            try operation()
        } catch let error as ValidationError {
            let path = error.path.first == "links" ? error.path : ["alignment"] + error.path
            throw ValidationError(path: path, reason: error.reason)
        }
    }
}

private extension WritingDescription {
    static func hasConventionSpeech(
        _ link: Link, in language: Language, reading: PreparedGrammaticalReading?,
        registeredReadings: [String: PreparedGrammaticalReading]?
    ) -> Bool {
        if let registeredReadings, let id = link.grammaticalReadingID {
            guard let registered = registeredReadings[id], !registered.phrase.forms.isEmpty else { return false }
            if let direct = link.spokenFormIDs, direct != registered.phrase.forms { return false }
            return registered.phrase.forms.allSatisfy { language.phonologicalForms[$0] != nil }
        }
        if let reading, link.grammaticalReadingID == reading.id {
            if let direct = link.spokenFormIDs, direct != reading.phrase.forms { return false }
            return reading.phrase.forms.allSatisfy { language.phonologicalForms[$0] != nil }
        }
        if let forms = link.spokenFormIDs {
            return !forms.isEmpty && forms.allSatisfy { language.phonologicalForms[$0] != nil }
        }
        // Another reading supplies its speech when explicitly selected and validated.
        return reading != nil && link.grammaticalReadingID?.isEmpty == false
    }

    static func validateConventionAlternatives(
        _ alternatives: [SpellingConvention.Alternative], unitTexts: Set<String>, in language: Language, at path: [String]
    ) throws {
        if alternatives.isEmpty {
            throw ValidationError(path: path, reason: "at least one correspondence alternative is required")
        }
        var seen: Set<SpellingConvention.Alternative> = []
        try alternatives.enumerated().forEach { index, alternative in
            let field = path + [String(index)]
            if !seen.insert(alternative).inserted {
                throw ValidationError(path: field, reason: "duplicate correspondence alternative")
            }
            if alternative.unitTexts.isEmpty {
                throw ValidationError(path: field + ["unitTexts"], reason: "an alternative requires written unit texts")
            }
            try alternative.unitTexts.enumerated().forEach { position, text in
                if !unitTexts.contains(text) {
                    throw ValidationError(path: field + ["unitTexts", String(position)], reason: "unknown written unit text in the writing system")
                }
            }
            switch alternative.target {
            case let .segments(ids):
                if ids.isEmpty {
                    throw ValidationError(path: field + ["target"], reason: "a spoken alternative requires underlying phoneme IDs")
                }
                try ids.enumerated().forEach { position, id in
                    if language.phonology.phonemes[id] == nil {
                        throw ValidationError(path: field + ["target", "phonemeIDs", String(position)], reason: "unknown underlying phoneme ID")
                    }
                }
            case .silent:
                break
            }
        }
    }

    static func validateConventionExceptions(
        _ convention: SpellingConvention, system: SpellingSystemEvidence, linkForID: (String) -> Link?,
        in language: Language, reading: PreparedGrammaticalReading?, registeredReadings: [String: PreparedGrammaticalReading]?,
        at path: [String]
    ) throws {
        var ids: Set<String> = []
        var entriesByLink: [String: Set<String>] = [:]
        try convention.exceptions.enumerated().forEach { index, exception in
            let path = path + [String(index)]
            if exception.id.isEmpty || !ids.insert(exception.id).inserted {
                throw ValidationError(path: path + ["id"], reason: "exception ID must be nonempty and unique")
            }
            if exception.entryID.isEmpty || convention.entryIDs?.contains(exception.entryID) == false {
                throw ValidationError(path: path + ["entryID"], reason: "exception entry must be within the convention's scope")
            }
            guard let link = linkForID(exception.linkID), link.systemID == convention.systemID,
                  system.unitIndicesBySpellingID[link.spellingID] != nil,
                  Self.hasConventionSpeech(link, in: language, reading: reading, registeredReadings: registeredReadings) else {
                let reason = reading == nil && registeredReadings == nil
                    ? "exception requires a segmented spelling and a resolvable speech link in the convention's system"
                    : "exception requires a segmented spelling and speech evidence in the convention's system"
                throw ValidationError(path: path + ["linkID"], reason: reason)
            }
            if !entriesByLink[exception.linkID, default: []].insert(exception.entryID).inserted {
                throw ValidationError(path: path + ["linkID"], reason: "another exception already applies to this entry and link")
            }
            try Self.validateConventionAlternatives(exception.alternatives, unitTexts: system.unitTexts,
                                                    in: language, at: path + ["alternatives"])
        }
    }
}
