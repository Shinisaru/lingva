public extension WritingDescription {
    /// An authored convention for one variety and writing system.
    struct SpellingConvention: Equatable, Sendable {
        public struct Alternative: Hashable, Sendable {
            public let target: Target
            /// Unit texts in logical order. Grouping and repeated positions are significant.
            public let unitTexts: [String]

            public init(unitTexts: [String], target: Target) {
                self.target = target
                self.unitTexts = unitTexts
            }
        }

        public struct Context: Equatable, Sendable {
            public let entryID: String?
            public let features: [String: PreparedGrammaticalReading.Feature.Value]

            public init(entryID: String? = nil, features: [String: PreparedGrammaticalReading.Feature.Value] = [:]) {
                self.entryID = entryID
                self.features = features
            }
        }

        public struct Exception: Equatable, Identifiable, Sendable {
            /// Replaces the regular alternatives for this entry and link.
            public let alternatives: [Alternative]
            public let entryID: String
            public let id: String
            public let linkID: String

            public init(id: String, entryID: String, linkID: String, alternatives: [Alternative]) {
                self.alternatives = alternatives
                self.entryID = entryID
                self.id = id
                self.linkID = linkID
            }
        }

        public enum Target: Hashable, Sendable {
            case segments([Phoneme.ID])
            case silent
        }

        public let alternatives: [Alternative]
        public let conditions: [String: String]
        public let entryIDs: Set<String>?
        public let exceptions: [Exception]
        public let id: String
        public let languageID: Language.ID
        public let systemID: String

        public init(
            id: String, languageID: Language.ID, systemID: String, entryIDs: Set<String>? = nil, conditions: [String: String] = [:],
            alternatives: [Alternative], exceptions: [Exception] = []
        ) {
            self.alternatives = alternatives
            self.conditions = conditions
            self.entryIDs = entryIDs
            self.exceptions = exceptions
            self.id = id
            self.languageID = languageID
            self.systemID = systemID
        }
    }

    struct SpellingConventionCheck: Equatable, Sendable {
        public enum Outcome: Equatable, Sendable {
            case conflicts
            case fits
            case insufficientInformation
            case notApplicable
        }

        public enum Reason: Equatable, Sendable {
            case alignmentGroupMismatch
            case conditionMismatch([String])
            case correspondenceMismatch
            case entryExcluded
            case matchesAlternative(Int)
            case missingAlignment([Int])
            case systemMismatch
            case unresolvedConditions([String])
            case unresolvedEntry
        }

        /// The alternatives considered once scope is established.
        public let alternatives: [SpellingConvention.Alternative]
        public let context: SpellingConvention.Context
        public let conventionID: String
        public let exceptionID: String?
        public let languageID: Language.ID
        public let link: Link
        public let observed: SpellingConvention.Target?
        public let outcome: Outcome
        public let reason: Reason
        public let unitPositions: [Int]
        public let unitTexts: [String]

        public init(
            conventionID: String, languageID: Language.ID, link: Link, context: SpellingConvention.Context,
            unitPositions: [Int], unitTexts: [String], alternatives: [SpellingConvention.Alternative],
            exceptionID: String?, observed: SpellingConvention.Target?, outcome: Outcome, reason: Reason
        ) {
            self.alternatives = alternatives
            self.context = context
            self.conventionID = conventionID
            self.exceptionID = exceptionID
            self.languageID = languageID
            self.link = link
            self.observed = observed
            self.outcome = outcome
            self.reason = reason
            self.unitPositions = unitPositions
            self.unitTexts = unitTexts
        }
    }

    /// Checks one selected written group on an explicit speech link using the caller's grammatical context.
    func checkSpellingConvention(
        _ convention: SpellingConvention, on linkID: String, unitPositions: [Int], context: SpellingConvention.Context,
        alignment: SpellingAlignment? = nil, in language: Language
    ) throws -> SpellingConventionCheck {
        try checkDirectSpelling(convention, on: linkID, unitPositions: unitPositions, context: context,
                                alignment: alignment, in: language, registeredReadings: nil)
    }
}

extension WritingDescription {
    static func evaluateSpellingConvention(
        _ convention: SpellingConvention, link: Link, system: WritingSystem, unitIDs: [String], formIDs: [PhonologicalForm.ID],
        unitPositions: [Int], context: SpellingConvention.Context, alignment: SpellingAlignment, in language: Language
    ) throws -> SpellingConventionCheck {
        let positions = try checkedConventionPositions(unitPositions, in: unitIDs.indices)
        let textByID = Dictionary(uniqueKeysWithValues: system.units.map { ($0.id, $0.text) })
        let texts = try positions.map { position in
            guard let text = textByID[unitIDs[position]] else {
                throw ValidationError(path: ["linkID"], reason: "the linked spelling refers to an unknown written unit")
            }
            return text
        }

        func result(
            _ reason: SpellingConventionCheck.Reason, alternatives: [SpellingConvention.Alternative] = [],
            exceptionID: String? = nil, observed: SpellingConvention.Target? = nil
        ) -> SpellingConventionCheck {
            .init(conventionID: convention.id, languageID: language.id, link: link, context: context,
                  unitPositions: positions, unitTexts: texts, alternatives: alternatives, exceptionID: exceptionID,
                  observed: observed, outcome: reason.outcome, reason: reason)
        }

        if let scope = convention.exclusion(for: link, context: context) { return result(scope) }
        let exception = convention.exceptions.first { $0.linkID == link.id && $0.entryID == context.entryID }
        let alternatives = exception?.alternatives ?? convention.alternatives
        let observation = try observeConventionGroup(positions, in: alignment, formIDs: formIDs, using: language)
        switch observation {
        case let .observed(target):
            let candidate = SpellingConvention.Alternative(unitTexts: texts, target: target)
            let reason = alternatives.firstIndex(of: candidate).map(SpellingConventionCheck.Reason.matchesAlternative)
                ?? .correspondenceMismatch
            return result(reason, alternatives: alternatives, exceptionID: exception?.id, observed: target)
        case let .incomplete(reason):
            return result(reason, alternatives: alternatives, exceptionID: exception?.id)
        }
    }

    func checkDirectSpelling(
        _ convention: SpellingConvention, on linkID: String, unitPositions: [Int], context: SpellingConvention.Context,
        alignment: SpellingAlignment?, in language: Language, registeredReadings: [String: PreparedGrammaticalReading]?
    ) throws -> SpellingConventionCheck {
        try Self.validateSpellingConvention(convention, languageID: languageID, systems: systems, links: links, in: language,
                                           registeredReadings: registeredReadings)
        try Self.validateSpellingContext(context)
        let alignment = alignment ?? .init(languageID: languageID, linkID: linkID, groups: [])
        if alignment.linkID != linkID {
            throw ValidationError(path: ["alignment", "linkID"], reason: "alignment belongs to another writing link")
        }
        guard let link = links.first(where: { $0.id == linkID }),
              let formIDs = link.spokenFormIDs, !formIDs.isEmpty,
              let system = systems.first(where: { $0.id == link.systemID }),
              let unitIDs = system.spellings.first(where: { $0.id == link.spellingID })?.unitIDs else {
            throw ValidationError(path: ["linkID"], reason: "a segmented spelling with an explicit speech link is required")
        }
        try Self.withConventionAlignmentDiagnostics { try validateAlignment(alignment, in: language) }
        return try Self.evaluateSpellingConvention(
            convention, link: link, system: system, unitIDs: unitIDs, formIDs: formIDs,
            unitPositions: unitPositions, context: context, alignment: alignment, in: language
        )
    }
}

private extension WritingDescription {
    enum ConventionObservation {
        case incomplete(SpellingConventionCheck.Reason)
        case observed(SpellingConvention.Target)
    }

    static func observeConventionGroup(
        _ positions: [Int], in alignment: SpellingAlignment, formIDs: [PhonologicalForm.ID], using language: Language
    ) throws -> ConventionObservation {
        let desired = Set(positions)
        guard let group = alignment.groups.first(where: { Set($0.unitPositions) == desired }) else {
            let covered = Set(alignment.groups.flatMap(\.unitPositions))
            let missing = positions.filter { !covered.contains($0) }
            return .incomplete(missing.isEmpty ? .alignmentGroupMismatch : .missingAlignment(missing))
        }
        switch group.target {
        case let .segments(spans):
            // Alignment validation has already resolved and bounded these addresses.
            var segments: [PhonologicalForm.ID: [Phoneme.ID]] = [:]
            let ids = try spans.sorted {
                ($0.formIndex, $0.segments.lowerBound) < ($1.formIndex, $1.segments.lowerBound)
            }.flatMap { span -> ArraySlice<Phoneme.ID> in
                let formID = formIDs[span.formIndex]
                if let existing = segments[formID] { return existing[span.segments] }
                guard let form = language.phonologicalForms[formID] else {
                    throw ValidationError(path: ["linkID"], reason: "unknown phonological form \(formID)")
                }
                let resolved = form.syllables.flatMap { $0.onset + $0.nucleus + $0.coda }
                segments[formID] = resolved
                return resolved[span.segments]
            }
            return .observed(.segments(ids))
        case .silent:
            return .observed(.silent)
        }
    }
}

private extension WritingDescription.SpellingConvention {
    func exclusion(for link: WritingDescription.Link, context: Context) -> WritingDescription.SpellingConventionCheck.Reason? {
        if link.systemID != systemID { return .systemMismatch }
        if let entryID = context.entryID, let entryIDs, !entryIDs.contains(entryID) { return .entryExcluded }
        let mismatches = conditions.keys.sorted().filter { key in
            switch context.features[key] {
            case let .specified(value): value != conditions[key]
            case .inapplicable: true
            case .unknown, nil: false
            }
        }
        if !mismatches.isEmpty { return .conditionMismatch(mismatches) }
        if context.entryID == nil && (entryIDs != nil || exceptions.contains(where: { $0.linkID == link.id })) {
            return .unresolvedEntry
        }
        let unknown = conditions.keys.sorted().filter { context.features[$0] == nil || context.features[$0] == .unknown }
        return unknown.isEmpty ? nil : .unresolvedConditions(unknown)
    }
}

private extension WritingDescription.SpellingConventionCheck.Reason {
    var outcome: WritingDescription.SpellingConventionCheck.Outcome {
        switch self {
        case .alignmentGroupMismatch, .correspondenceMismatch: .conflicts
        case .conditionMismatch, .entryExcluded, .systemMismatch: .notApplicable
        case .matchesAlternative: .fits
        case .missingAlignment, .unresolvedConditions, .unresolvedEntry: .insufficientInformation
        }
    }
}
