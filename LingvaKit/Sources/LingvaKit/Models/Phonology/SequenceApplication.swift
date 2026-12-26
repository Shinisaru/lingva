import Foundation

/// One application of a sequence rule. Ranges count segments from the beginning of each word.
/// A deletion has an empty output range at the site of the change.
public struct SequenceApplication: Equatable, Sendable {
    public let inputRange: Range<Int>
    public let outputRange: Range<Int>
    public let ruleID: String

    public init(ruleID: String, inputRange: Range<Int>, outputRange: Range<Int>) {
        self.inputRange = inputRange
        self.outputRange = outputRange
        self.ruleID = ruleID
    }
}

/// A conflict or invalid surface syllable encountered when applying sequence rules to a word.
public enum SequenceRealizationError: Equatable, LocalizedError {
    case discontinuousSyllable(outputIndex: Int)
    case missingNucleus(outputSyllable: Int)
    case outOfOrderConstituent(outputIndex: Int, constituent: Syllable.Constituent)
    case overlappingMatches(firstRule: String, firstRange: Range<Int>, secondRule: String, secondRange: Range<Int>)

    public var errorDescription: String? {
        switch self {
        case let .discontinuousSyllable(index):
            "output segment \(index) returns to a syllable that has already ended"
        case let .missingNucleus(syllable):
            "output syllable \(syllable) has no nucleus"
        case let .outOfOrderConstituent(index, constituent):
            "output segment \(index) places \(constituent.rawValue) after a later syllable constituent"
        case let .overlappingMatches(first, firstRange, second, secondRange):
            "sequence rule `\(first)` at \(firstRange) overlaps rule `\(second)` at \(secondRange)"
        }
    }
}
