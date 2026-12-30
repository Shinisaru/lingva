public extension ClauseStructure {
    /// Validates reusable syntax declarations against this variety and the supplied phrase patterns.
    /// Each order alternative is checked independently. An empty list leaves order unconstrained.
    func validateConstructionDeclarations(
        phrasePatterns: [PhrasePattern] = [], clausePatterns: [ClausePattern] = []
    ) throws {
        _ = try validatedOvertPhraseIDs(phrasePatterns: phrasePatterns, clausePatterns: clausePatterns)
    }
}

extension ClauseStructure {
    /// Returns the feasible overt phrase patterns after checking all declarations.
    func validatedOvertPhraseIDs(phrasePatterns: [PhrasePattern], clausePatterns: [ClausePattern]) throws -> Set<String> {
        let phraseIndices = try Self.declarationIndices(phrasePatterns, path: ["phrasePatterns"])
        _ = try Self.declarationIndices(clausePatterns, path: ["clausePatterns"])
        let entryIDs = Set(words.entries.map(\.id))
        let phraseIDs = Set(phraseIndices.keys)
        let agreementIDs = Set(constructions.map(\.id))

        try phrasePatterns.enumerated().forEach { index, pattern in
            let path = ["phrasePatterns", String(index)]
            try validateConstructionSlots(pattern.slots, entryIDs: entryIDs, phraseIDs: phraseIDs, inClause: false, path: path)
        }
        let overtPhrases = Self.overtPhraseIDs(phrasePatterns, indices: phraseIndices)
        try phrasePatterns.enumerated().forEach { index, pattern in
            try Self.validateConstructionFeasibility(
                pattern.slots, orderAlternatives: pattern.orderAlternatives, overtPhrases: overtPhrases,
                path: ["phrasePatterns", String(index)]
            )
        }
        try clausePatterns.enumerated().forEach { index, pattern in
            let path = ["clausePatterns", String(index)]
            if let agreement = pattern.agreementConstructionID, !agreementIDs.contains(agreement) {
                throw Grammar.ValidationError(path: path + ["agreementConstructionID"], reason: "unknown agreement construction")
            }
            try validateConstructionSlots(pattern.slots, entryIDs: entryIDs, phraseIDs: phraseIDs, inClause: true, path: path)
            try Self.validateConstructionFeasibility(
                pattern.slots, orderAlternatives: pattern.orderAlternatives, overtPhrases: overtPhrases, path: path
            )
        }
        return overtPhrases
    }
}

private extension ClauseStructure {
    struct PhraseSlotAddress: Hashable {
        let phrase: Int
        let slot: Int
    }

    struct PrecedenceEdge {
        let constraint: Int
        let destination: Int
    }

    enum PrecedenceVisit {
        case active
        case complete
        case unseen
    }

    static func declarationIndices<Declaration: Identifiable>(
        _ declarations: [Declaration], path: [String]
    ) throws -> [String: Int] where Declaration.ID == String {
        try declarations.enumerated().reduce(into: [:]) { indices, row in
            let id = row.element.id
            let field = path + [String(row.offset), "id"]
            if id.isEmpty { throw Grammar.ValidationError(path: field, reason: "empty ID") }
            if indices.updateValue(row.offset, forKey: id) != nil {
                throw Grammar.ValidationError(path: field, reason: "duplicate ID `\(id)`")
            }
        }
    }

    static func orderEndpoint(
        _ id: String, indices: [String: Int], overtSlots: Set<String>, path: [String]
    ) throws -> Int {
        guard let index = indices[id] else {
            throw Grammar.ValidationError(path: path, reason: "unknown slot `\(id)`")
        }
        if !overtSlots.contains(id) {
            throw Grammar.ValidationError(path: path, reason: "precedence requires a slot that can be overt")
        }
        return index
    }

    static func overtPhraseIDs(_ phrases: [PhrasePattern], indices: [String: Int]) -> Set<String> {
        var waiting: Set<PhraseSlotAddress> = []
        let requiredCounts = phrases.map { $0.slots.count { $0.cardinality.minimum > 0 } }
        var remaining = requiredCounts.map { max(1, $0) }
        var dependents = Array(repeating: [PhraseSlotAddress](), count: phrases.count)
        var ready: [Int] = []

        func recordOvertSlot(in phrase: Int) {
            guard remaining[phrase] > 0 else { return }
            remaining[phrase] -= 1
            if remaining[phrase] == 0 { ready.append(phrase) }
        }

        // All required slots must be overt. With only optional slots, one must be able to contribute a word.
        phrases.enumerated().forEach { phraseIndex, phrase in
            phrase.slots.enumerated().forEach { slotIndex, slot in
                guard slot.cardinality.maximum != 0,
                      requiredCounts[phraseIndex] == 0 || slot.cardinality.minimum > 0 else { return }
                let nested = slot.allowedFillers.compactMap { filler -> Int? in
                    switch filler {
                    case let .phrase(id): indices[id]
                    case .word, .lexicalEntry: nil
                    }
                }
                if nested.count < slot.allowedFillers.count {
                    recordOvertSlot(in: phraseIndex)
                } else {
                    let address = PhraseSlotAddress(phrase: phraseIndex, slot: slotIndex)
                    waiting.insert(address)
                    nested.forEach { dependents[$0].append(address) }
                }
            }
        }

        while let phrase = ready.popLast() {
            dependents[phrase].forEach { address in
                if waiting.remove(address) != nil { recordOvertSlot(in: address.phrase) }
            }
        }
        return Set(remaining.indices.filter { remaining[$0] == 0 }.map { phrases[$0].id })
    }

    static func validateConstructionFeasibility(
        _ slots: [Slot], orderAlternatives: [OrderAlternative], overtPhrases: Set<String>, path: [String]
    ) throws {
        let overtSlots = try slots.enumerated().reduce(into: Set<String>()) { result, row in
            let (index, slot) = row
            guard slot.expression != .unexpressed, slot.cardinality.maximum != 0 else { return }
            let hasOvertFiller = slot.allowedFillers.contains { filler in
                switch filler {
                case let .phrase(id): overtPhrases.contains(id)
                case .word, .lexicalEntry: true
                }
            }
            if !hasOvertFiller && slot.cardinality.minimum > 0 && slot.expression == .overt {
                throw Grammar.ValidationError(
                    path: path + ["slots", String(index), "allowedFillers"],
                    reason: "required overt slot has no filler that can contribute a word"
                )
            }
            if hasOvertFiller { result.insert(slot.id) }
        }
        try validateConstructionOrder(orderAlternatives, slots: slots, overtSlots: overtSlots, path: path)
    }

    static func validateConstructionOrder(
        _ alternatives: [OrderAlternative], slots: [Slot], overtSlots: Set<String>, path: [String]
    ) throws {
        let field = path + ["orderAlternatives"]
        _ = try declarationIndices(alternatives, path: field)
        let indices = Dictionary(uniqueKeysWithValues: slots.enumerated().map { ($0.element.id, $0.offset) })
        try alternatives.enumerated().forEach { index, alternative in
            let constraintsPath = field + [String(index), "constraints"]
            if alternative.constraints.isEmpty {
                throw Grammar.ValidationError(path: constraintsPath, reason: "an order alternative requires at least one constraint")
            }
            var edges = Array(repeating: [PrecedenceEdge](), count: slots.count)
            var seen: Set<Precedence> = []
            try alternative.constraints.enumerated().forEach { constraintIndex, constraint in
                let field = constraintsPath + [String(constraintIndex)]
                let earlier = try orderEndpoint(constraint.earlierSlotID, indices: indices, overtSlots: overtSlots,
                                                path: field + ["earlierSlotID"])
                let later = try orderEndpoint(constraint.laterSlotID, indices: indices, overtSlots: overtSlots,
                                              path: field + ["laterSlotID"])
                if earlier == later {
                    throw Grammar.ValidationError(path: field + ["laterSlotID"], reason: "a slot cannot precede itself")
                }
                if !seen.insert(constraint).inserted {
                    throw Grammar.ValidationError(path: field, reason: "duplicate precedence constraint")
                }
                edges[earlier].append(.init(constraint: constraintIndex, destination: later))
            }
            try validatePrecedence(edges, path: constraintsPath)
        }
    }

    static func validatePrecedence(_ edges: [[PrecedenceEdge]], path: [String]) throws {
        var visits = Array(repeating: PrecedenceVisit.unseen, count: edges.count)
        try edges.indices.forEach { root in
            guard visits[root] == .unseen else { return }
            var stack = [(slot: root, next: 0)]
            visits[root] = .active
            while let frame = stack.popLast() {
                if frame.next == edges[frame.slot].count {
                    visits[frame.slot] = .complete
                    continue
                }
                stack.append((frame.slot, frame.next + 1))
                let edge = edges[frame.slot][frame.next]
                switch visits[edge.destination] {
                case .active:
                    throw Grammar.ValidationError(path: path + [String(edge.constraint)], reason: "cyclic precedence within order alternative")
                case .complete:
                    break
                case .unseen:
                    visits[edge.destination] = .active
                    stack.append((edge.destination, 0))
                }
            }
        }
    }

    func validateConstructionSlots(
        _ slots: [Slot], entryIDs: Set<String>, phraseIDs: Set<String>, inClause: Bool, path: [String]
    ) throws {
        let field = path + ["slots"]
        _ = try Self.declarationIndices(slots, path: field)
        try slots.enumerated().forEach { index, slot in
            let path = field + [String(index)]
            if slot.cardinality.minimum < 0 {
                throw Grammar.ValidationError(path: path + ["cardinality", "minimum"], reason: "minimum must be nonnegative")
            }
            if let maximum = slot.cardinality.maximum, maximum < slot.cardinality.minimum {
                throw Grammar.ValidationError(path: path + ["cardinality", "maximum"], reason: "maximum is less than minimum")
            }
            if let relation = slot.relationID {
                if !inClause {
                    throw Grammar.ValidationError(path: path + ["relationID"], reason: "a phrase slot cannot declare a clause argument relation")
                }
                if !relationIDs.contains(relation) {
                    throw Grammar.ValidationError(path: path + ["relationID"], reason: "unknown grammatical relation")
                }
            }
            if slot.expression != .overt && slot.relationID == nil {
                throw Grammar.ValidationError(path: path + ["expression"], reason: "unexpressed expression requires a clause argument relation")
            }
            if slot.expression == .unexpressed && !slot.allowedFillers.isEmpty {
                throw Grammar.ValidationError(path: path + ["allowedFillers"], reason: "an unexpressed slot cannot have overt fillers")
            }
            if slot.expression != .unexpressed && slot.allowedFillers.isEmpty {
                throw Grammar.ValidationError(path: path + ["allowedFillers"], reason: "an overt slot requires an allowed filler")
            }
            var seen: Set<Filler> = []
            try slot.allowedFillers.enumerated().forEach { fillerIndex, filler in
                let field = path + ["allowedFillers", String(fillerIndex)]
                if !seen.insert(filler).inserted {
                    throw Grammar.ValidationError(path: field, reason: "duplicate allowed filler")
                }
                switch filler {
                case let .lexicalEntry(id):
                    if !entryIDs.contains(id) {
                        throw Grammar.ValidationError(path: field, reason: "unknown lexical entry `\(id)`")
                    }
                case let .phrase(id):
                    if !phraseIDs.contains(id) {
                        throw Grammar.ValidationError(path: field, reason: "unknown phrase pattern `\(id)`")
                    }
                case .word:
                    break
                }
            }
        }
    }
}
