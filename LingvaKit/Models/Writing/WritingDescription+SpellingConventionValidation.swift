extension WritingDescription {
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

    func validateConventionAlignment(_ alignment: SpellingAlignment, in language: Language) throws {
        do {
            try validateAlignment(alignment, in: language)
        } catch let error as ValidationError {
            let path = error.path.first == "links" ? error.path : ["alignment"] + error.path
            throw ValidationError(path: path, reason: error.reason)
        }
    }

    func validateSpellingConvention(_ convention: SpellingConvention, in language: Language) throws {
        let path = ["convention"]
        if convention.id.isEmpty {
            throw ValidationError(path: path + ["id"], reason: "empty convention ID")
        }
        if convention.languageID != languageID || language.id != languageID {
            throw ValidationError(path: path + ["languageID"], reason: "convention, writing and speech must belong to the same variety")
        }
        guard let system = systems.first(where: { $0.id == convention.systemID }) else {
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
        let unitTexts = Set(system.units.map(\.text))
        try Self.validateConventionAlternatives(convention.alternatives, unitTexts: unitTexts, in: language, at: path + ["alternatives"])
        try validateConventionExceptions(convention, system: system, unitTexts: unitTexts, in: language)
    }
}

private extension WritingDescription {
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

    func validateConventionExceptions(
        _ convention: SpellingConvention, system: WritingSystem, unitTexts: Set<String>, in language: Language
    ) throws {
        let linksByID = Dictionary(uniqueKeysWithValues: links.map { ($0.id, $0) })
        let segmented = Set(system.spellings.filter { $0.unitIDs != nil }.map(\.id))
        var ids: Set<String> = []
        var entriesByLink: [String: Set<String>] = [:]
        try convention.exceptions.enumerated().forEach { index, exception in
            let path = ["convention", "exceptions", String(index)]
            if exception.id.isEmpty || !ids.insert(exception.id).inserted {
                throw ValidationError(path: path + ["id"], reason: "exception ID must be nonempty and unique")
            }
            if exception.entryID.isEmpty || convention.entryIDs?.contains(exception.entryID) == false {
                throw ValidationError(path: path + ["entryID"], reason: "exception entry must be within the convention's scope")
            }
            guard let link = linksByID[exception.linkID], link.systemID == convention.systemID,
                  segmented.contains(link.spellingID), let forms = link.spokenFormIDs, !forms.isEmpty,
                  forms.allSatisfy({ language.phonologicalForms[$0] != nil }) else {
                throw ValidationError(path: path + ["linkID"],
                                      reason: "exception requires a segmented spelling and a resolvable speech link in the convention's system")
            }
            if !entriesByLink[exception.linkID, default: []].insert(exception.entryID).inserted {
                throw ValidationError(path: path + ["linkID"], reason: "another exception already applies to this entry and link")
            }
            try Self.validateConventionAlternatives(exception.alternatives, unitTexts: unitTexts, in: language, at: path + ["alternatives"])
        }
    }
}
