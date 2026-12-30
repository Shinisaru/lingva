import Foundation

/// A complete word's realization and the feature changes that contributed to it.
public struct WordRealizationTrace: Equatable {
    /// Indices count occurrences from the start of the input word. The initial underlying pass has no stage ID.
    public struct Change: Hashable, Sendable {
        public let donorIndex: Int?
        public let rule: AllophonicRule.FeatureChange
        public let targetIndex: Int
        public let triggerIndex: Int?

        public init(rule: AllophonicRule.FeatureChange, targetIndex: Int, triggerIndex: Int?, donorIndex: Int?) {
            self.donorIndex = donorIndex
            self.rule = rule
            self.targetIndex = targetIndex
            self.triggerIndex = triggerIndex
        }
    }

    public let alignment: SequenceAlignment
    /// Changes observed under every compatible assignment of syllable stress.
    public let guaranteedChanges: Set<Change>
    /// Additional changes observed under some compatible assignments of syllable stress.
    public let possibleChanges: Set<Change>
    /// Surface stress and mora evidence for a sequence analysis or authored form, including any supplied lexical tones.
    public let prosody: AlignedProsody?
    public let syllables: [SyllableRealization]

    public init(syllables: [SyllableRealization], guaranteedChanges: Set<Change>, possibleChanges: Set<Change>) {
        self.init(syllables: syllables, guaranteedChanges: guaranteedChanges, possibleChanges: possibleChanges,
                  alignment: SequenceAlignment(syllables: syllables), prosody: nil)
    }

    init(syllables: [SyllableRealization], guaranteedChanges: Set<Change>, possibleChanges: Set<Change>,
         alignment: SequenceAlignment, prosody: AlignedProsody?) {
        self.alignment = alignment
        self.guaranteedChanges = guaranteedChanges
        self.possibleChanges = possibleChanges
        self.prosody = prosody
        self.syllables = syllables
    }
}

public extension WordRealizationTrace.Change {
    var stageID: String? { rule.stageID }
}

public struct CompletePhonologicalWordRequiredError: Equatable, LocalizedError {
    public init() {}

    public var errorDescription: String? { "this phonology requires a complete phonological word for realization" }
}
