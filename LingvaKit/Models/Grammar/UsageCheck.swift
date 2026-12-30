/// A checked lexical selection and the evidence for its supplied usage.
public struct UsageCheck: Equatable, Sendable {
    public enum Outcome: Equatable, Sendable {
        case conflicts
        case fits
        case insufficientInformation
        case unconstrained
    }

    public struct RequirementCheck: Equatable, Sendable {
        public let observedValue: String?
        public let requirement: UsageCondition.Requirement

        public init(requirement: UsageCondition.Requirement, observedValue: String?) {
            self.observedValue = observedValue
            self.requirement = requirement
        }
    }

    public let condition: UsageCondition
    public let context: UsageContext
    public let entry: WordEntry
    public let form: WordForm?
    public let participants: [UsageContext.Role: ClauseReading.Participant]
    public let readingID: String
    public let requirementChecks: [RequirementCheck]
    public let sense: WordEntry.Sense?
    public let word: PreparedGrammaticalReading.Word

    public init(
        condition: UsageCondition, context: UsageContext, entry: WordEntry, form: WordForm?,
        participants: [UsageContext.Role: ClauseReading.Participant], readingID: String,
        requirementChecks: [RequirementCheck], sense: WordEntry.Sense?, word: PreparedGrammaticalReading.Word
    ) {
        self.condition = condition
        self.context = context
        self.entry = entry
        self.form = form
        self.participants = participants
        self.readingID = readingID
        self.requirementChecks = requirementChecks
        self.sense = sense
        self.word = word
    }
}

public extension UsageCheck {
    /// A known conflict decides the overall check. Every unresolved requirement remains inspectable.
    var outcome: Outcome {
        if requirementChecks.contains(where: { $0.outcome == .conflicts }) { return .conflicts }
        if requirementChecks.contains(where: { $0.outcome == .insufficientInformation }) { return .insufficientInformation }
        return requirementChecks.isEmpty ? .unconstrained : .fits
    }
}

public extension UsageCheck.RequirementCheck {
    var outcome: UsageCheck.Outcome {
        guard let observedValue else { return .insufficientInformation }
        return requirement.allowedValues.contains(observedValue) ? .fits : .conflicts
    }
}
