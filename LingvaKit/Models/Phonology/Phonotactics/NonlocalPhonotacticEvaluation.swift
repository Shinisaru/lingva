import Foundation

/// Categorical violations and additive preferences, reported independently.
public struct NonlocalPhonotacticEvaluation: Equatable, Sendable {
    public enum DomainOccurrence: Equatable, Sendable {
        case root(index: Int)
        case word
    }

    public struct Match: Equatable, Sendable {
        public let domain: DomainOccurrence
        public let interveningCount: Int
        /// Both endpoints address the full underlying word, even for a root rule.
        public let leftSegmentIndex: Int
        public let rightSegmentIndex: Int
        public let ruleID: NonlocalPhonotacticRule.ID

        public init(
            ruleID: NonlocalPhonotacticRule.ID, domain: DomainOccurrence, leftSegmentIndex: Int,
            rightSegmentIndex: Int, interveningCount: Int
        ) {
            self.domain = domain
            self.interveningCount = interveningCount
            self.leftSegmentIndex = leftSegmentIndex
            self.rightSegmentIndex = rightSegmentIndex
            self.ruleID = ruleID
        }
    }

    public struct Penalty: Equatable, Sendable {
        public let match: Match
        public let weight: Int

        public init(match: Match, weight: Int) {
            self.match = match
            self.weight = weight
        }
    }

    /// True when a root projection was supplied, including a list with no roots.
    public let evaluatedRootScope: Bool
    public let penalties: [Penalty]
    public let totalPenalty: Int
    public let violations: [Match]

    public init(evaluatedRootScope: Bool, penalties: [Penalty], totalPenalty: Int, violations: [Match]) {
        self.evaluatedRootScope = evaluatedRootScope
        self.penalties = penalties
        self.totalPenalty = totalPenalty
        self.violations = violations
    }
}

public enum NonlocalPhonotacticEvaluationError: Equatable, LocalizedError {
    case emptyRoot(index: Int)
    case invalidRootSegment(rootIndex: Int, position: Int, segmentIndex: Int)
    case nonIncreasingRootSegment(rootIndex: Int, position: Int, segmentIndex: Int)
    case penaltyOverflow(NonlocalPhonotacticEvaluation.Match)
    case reusedRootSegment(rootIndex: Int, position: Int, segmentIndex: Int)
}

public struct NonlocalPhonotacticError: Equatable, LocalizedError {
    public let left: PhonotacticError.Location
    public let right: PhonotacticError.Location
    public let violation: NonlocalPhonotacticEvaluation.Match

    public init(violation: NonlocalPhonotacticEvaluation.Match, left: PhonotacticError.Location, right: PhonotacticError.Location) {
        self.left = left
        self.right = right
        self.violation = violation
    }
}

public extension NonlocalPhonotacticEvaluationError {
    var errorDescription: String? {
        switch self {
        case let .emptyRoot(index):
            "roots[\(index)] must cover at least one underlying segment"
        case let .invalidRootSegment(root, position, index):
            "roots[\(root)][\(position)] names segment \(index) outside the underlying word"
        case let .nonIncreasingRootSegment(root, position, index):
            "roots[\(root)][\(position)] must follow its preceding segment in the underlying word, got \(index)"
        case let .penaltyOverflow(match):
            "the penalty total exceeds Int.max at \(match.description)"
        case let .reusedRootSegment(root, position, index):
            "roots[\(root)][\(position)] reuses underlying segment \(index)"
        }
    }
}

public extension NonlocalPhonotacticError {
    var errorDescription: String? {
        "\(violation.description) forbids the pair from syllable \(left.syllableIndex), \(left.constituent.rawValue) position \(left.position) to syllable \(right.syllableIndex), \(right.constituent.rawValue) position \(right.position)"
    }
}

private extension NonlocalPhonotacticEvaluation.Match {
    var description: String {
        let domain: String
        switch self.domain {
        case let .root(index): domain = "root \(index)"
        case .word: domain = "word"
        }
        return "nonlocal rule `\(ruleID)` in \(domain) at underlying segments \(leftSegmentIndex) and \(rightSegmentIndex) with \(interveningCount) intervening members"
    }
}
