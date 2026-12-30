public extension ClauseStructure {
    /// Checks the authored conditions against context for one selected word in a detailed clause reading.
    func checkUsage(
        _ condition: UsageCondition, for wordID: String, context: UsageContext, in reading: ClauseReading
    ) throws -> UsageCheck {
        try validate(reading)
        return try evaluateUsage(condition, for: wordID, context: context, in: reading)
    }

    /// Checks the selected word in a reading with supplied whole-form coverage.
    func checkUsage(
        _ condition: UsageCondition, for wordID: String, context: UsageContext, in reading: ClauseReading,
        language: Language, wholeForms: [WordStructure.WholeFormCoverage]
    ) throws -> UsageCheck {
        try validateCoverage(of: reading, in: language, wholeForms: wholeForms)
        return try evaluateUsage(condition, for: wordID, context: context, in: reading)
    }
}

extension ClauseStructure {
    func usageCheck(
        _ condition: UsageCondition, word: PreparedGrammaticalReading.Word, reference: PreparedGrammaticalReading.Word.LexicalReference,
        entry: WordEntry, context: UsageContext, in reading: ClauseReading,
        participantsByID: [String: ClauseReading.Participant]? = nil
    ) throws -> UsageCheck {
        let participants = try usageParticipants(
            in: participantsByID ?? Dictionary(uniqueKeysWithValues: reading.participants.map { ($0.id, $0) }), context: context
        )
        let checks = condition.requirements.map {
            UsageCheck.RequirementCheck(requirement: $0, observedValue: usageValue(for: $0.dimension, context: context))
        }
        return UsageCheck(
            condition: condition, context: context, entry: entry,
            form: entry.forms.first { $0.id == reference.formID }, participants: participants,
            readingID: reading.grammarReading.id, requirementChecks: checks,
            sense: entry.senses.first { $0.id == reference.senseID }, word: word
        )
    }

    func usageWord(
        for wordID: String, in reading: ClauseReading
    ) throws -> (PreparedGrammaticalReading.Word, PreparedGrammaticalReading.Word.LexicalReference) {
        try usageWord(reading.grammarReading.words.first { $0.id == wordID })
    }

    func usageWord(
        _ supplied: PreparedGrammaticalReading.Word?
    ) throws -> (PreparedGrammaticalReading.Word, PreparedGrammaticalReading.Word.LexicalReference) {
        guard let word = supplied else {
            throw Grammar.ValidationError(path: ["wordID"], reason: "unknown word occurrence")
        }
        guard let reference = word.lexicalReference else {
            throw Grammar.ValidationError(path: ["wordID"], reason: "word occurrence has no selected lexical entry")
        }
        return (word, reference)
    }

    func validateUsageRequirements(_ requirements: [UsageCondition.Requirement], path: [String]) throws {
        var seen: Set<UsageCondition.Dimension> = []
        try requirements.enumerated().forEach { index, requirement in
            let path = path + [String(index)]
            if !seen.insert(requirement.dimension).inserted {
                throw Grammar.ValidationError(path: path + ["dimension"], reason: "repeated usage dimension")
            }
            if requirement.allowedValues.isEmpty || requirement.allowedValues.contains("") {
                throw Grammar.ValidationError(path: path + ["allowedValues"], reason: "supply at least one nonempty value")
            }
        }
    }
}

private extension ClauseStructure {
    func evaluateUsage(
        _ condition: UsageCondition, for wordID: String, context: UsageContext, in reading: ClauseReading
    ) throws -> UsageCheck {
        let entry = try usageEntry(for: condition)
        let (word, reference) = try usageWord(for: wordID, in: reading)
        if reference.entryID != entry.id {
            throw Grammar.ValidationError(path: ["condition", "entryID"], reason: "entry differs from the occurrence's selection")
        }
        if let formID = condition.formID, reference.formID != formID {
            throw Grammar.ValidationError(path: ["condition", "formID"], reason: "form differs from the occurrence's selection")
        }
        return try usageCheck(condition, word: word, reference: reference, entry: entry, context: context, in: reading)
    }

    func usageEntry(for condition: UsageCondition) throws -> WordEntry {
        if condition.languageID != words.grammar.languageID {
            throw Grammar.ValidationError(path: ["condition", "languageID"], reason: "usage condition belongs to another variety")
        }
        guard let entry = words.entries.first(where: { $0.id == condition.entryID }) else {
            throw Grammar.ValidationError(path: ["condition", "entryID"], reason: "unknown entry")
        }
        if let formID = condition.formID, !entry.forms.contains(where: { $0.id == formID }) {
            throw Grammar.ValidationError(path: ["condition", "formID"], reason: "unknown form on the condition's entry")
        }
        try validateUsageRequirements(condition.requirements, path: ["condition", "requirements"])
        return entry
    }

    func usageParticipants(
        in index: [String: ClauseReading.Participant], context: UsageContext
    ) throws -> [UsageContext.Role: ClauseReading.Participant] {
        if context.register == "" {
            throw Grammar.ValidationError(path: ["context", "register"], reason: "empty register value")
        }
        if context.addresseeCount == "" {
            throw Grammar.ValidationError(path: ["context", "addresseeCount"], reason: "empty addressee count value")
        }
        return try UsageContext.Role.allCases.reduce(into: [:]) { participants, role in
            if context.politeness[role] == "" {
                throw Grammar.ValidationError(path: ["context", "politeness", role.rawValue], reason: "empty politeness value")
            }
            guard let id = context.participants[role] else { return }
            guard let participant = index[id] else {
                throw Grammar.ValidationError(path: ["context", "participants", role.rawValue], reason: "unknown participant in this reading")
            }
            participants[role] = participant
        }
    }

    func usageValue(for dimension: UsageCondition.Dimension, context: UsageContext) -> String? {
        switch dimension {
        case .addresseeCount: context.addresseeCount
        case let .politeness(role): context.politeness[role]
        case .register: context.register
        }
    }
}
