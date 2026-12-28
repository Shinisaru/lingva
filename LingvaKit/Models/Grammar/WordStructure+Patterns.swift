extension WordStructure {
    static func applicability(of pattern: Pattern, to form: WordForm, on entry: WordEntry) -> Check.Outcome {
        if let scope = pattern.entryIDs, !scope.contains(entry.id) { return .notApplicable }
        let values = pattern.when.map { category, expected -> Check.Outcome in
            switch form.features[category]?.value {
            case let .specified(value): value == expected ? .fits : .notApplicable
            case .inapplicable: .notApplicable
            case .unknown, nil: .insufficientInformation
            }
        }
        if values.contains(.notApplicable) { return .notApplicable }
        return values.contains(.insufficientInformation) ? .insufficientInformation : .fits
    }

    func check(_ form: WordForm, on entry: WordEntry, against pattern: Pattern) -> Check {
        let scope = Self.applicability(of: pattern, to: form, on: entry)
        let underlying = Self.evaluateOrder(pattern.order, in: form)
        if scope != .fits {
            let outcome = underlying == .notApplicable ? .notApplicable : scope
            return Check(outcome: outcome, patternOutcome: outcome)
        }
        let values = form.features.mapValues(\.value)
        let scoped = exceptions.filter { $0.entryID == entry.id && $0.patternID == pattern.id }
        let explicit = scoped.filter { $0.formID == form.id }
        if explicit.contains(where: { $0.effect == .additional }) {
            return Check(outcome: .licensedByException, patternOutcome: underlying, exceptionIDs: explicit.map(\.id))
        }
        if !explicit.isEmpty {
            let outcome: Check.Outcome = hasResolvedValueScope(form) ? .licensedByException : .insufficientInformation
            return Check(outcome: outcome, patternOutcome: underlying, exceptionIDs: explicit.map(\.id))
        }
        if !hasResolvedValueScope(form) { return Check(outcome: underlying, patternOutcome: underlying) }
        let replacements = scoped.compactMap { exception -> String? in
            guard exception.effect == .replacement,
                  let replacement = entry.forms.first(where: { $0.id == exception.formID }),
                  replacement.features.mapValues(\.value) == values, hasResolvedValueScope(replacement) else { return nil }
            return exception.id
        }
        if !replacements.isEmpty {
            return Check(outcome: .conflicts, patternOutcome: underlying, exceptionIDs: replacements)
        }
        return Check(outcome: underlying, patternOutcome: underlying)
    }
}

extension WordStructure.Pattern.Order {
    var morphemeIDs: (String, String) {
        switch self {
        case let .before(first, second), let .eitherOrder(first, second): (first, second)
        }
    }
}

private extension WordStructure {
    static func evaluateOrder(_ rule: Pattern.Order, in form: WordForm) -> Check.Outcome {
        guard let morphemes = form.morphemes else { return .insufficientInformation }
        let (first, second) = rule.morphemeIDs
        let byID = Dictionary(uniqueKeysWithValues: morphemes.map { ($0.id, $0.morphemeID) })
        if !byID.values.contains(first) || !byID.values.contains(second) { return .notApplicable }
        guard let order = form.order else { return .insufficientInformation }
        let ordered = order.compactMap { byID[$0] }
        guard let firstStart = ordered.firstIndex(of: first), let firstEnd = ordered.lastIndex(of: first),
              let secondStart = ordered.firstIndex(of: second), let secondEnd = ordered.lastIndex(of: second) else {
            return .insufficientInformation
        }
        switch rule {
        case .before: return firstEnd < secondStart ? .fits : .conflicts
        case .eitherOrder: return firstEnd < secondStart || secondEnd < firstStart ? .fits : .conflicts
        }
    }

    func hasResolvedValueScope(_ form: WordForm) -> Bool {
        guard form.morphemes != nil,
              !form.features.isEmpty || grammar.categories.isEmpty,
              !form.features.values.contains(where: { $0.value == .unknown }) else { return false }
        do {
            try grammar.validateExpressions(in: form, path: ["features"], allowsIncomplete: false)
            return true
        } catch {
            return false
        }
    }
}
