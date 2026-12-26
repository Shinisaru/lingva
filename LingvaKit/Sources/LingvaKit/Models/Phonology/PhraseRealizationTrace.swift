/// A phrase reading and its word-level evidence in the same occurrence order.
public struct PhraseRealizationTrace: Equatable {
    /// True when another word may follow across the last visible word edge.
    public let openRight: Bool
    public let phrase: PhonologicalPhrase
    public let prosody: PhraseProsody
    /// The surface words after applying cross-word rules.
    public let syllables: [[SyllableRealization]]
    /// Word-level phones, alignment and projected lexical tones before phrase rules.
    public let wordTraces: [WordRealizationTrace]

    public init(phrase: PhonologicalPhrase, prosody: PhraseProsody, syllables: [[SyllableRealization]],
                wordTraces: [WordRealizationTrace], openRight: Bool = false) {
        self.openRight = openRight
        self.phrase = phrase
        self.prosody = prosody
        self.syllables = syllables
        self.wordTraces = wordTraces
    }
}
