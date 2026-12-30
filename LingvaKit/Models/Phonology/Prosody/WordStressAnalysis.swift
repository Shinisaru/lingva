/// An assigned word and the metrical feet supplied by its regular secondary-stress pattern.
public struct WordStressAnalysis: Equatable {
    public struct Foot: Equatable, Sendable {
        /// The zero-based syllable indices of a binary foot. The first is its metrical head.
        public let syllables: Range<Int>

        public init(syllables: Range<Int>) {
            self.syllables = syllables
        }
    }

    /// Ordered from the start of the word. Preserved lexical annotations can override the computed stress within a foot.
    public let feet: [Foot]
    public let word: PhonologicalWord

    public init(feet: [Foot], word: PhonologicalWord) {
        self.feet = feet
        self.word = word
    }
}
