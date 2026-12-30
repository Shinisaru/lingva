/// A phrase reading and its word-level evidence in the same occurrence order.
public struct PhraseRealizationTrace: Equatable {
    /// Correspondence for structural edits made after the word-local traces.
    public let connectedSpeechAlignment: ConnectedSpeechAlignment?
    /// True when another word may follow across the last visible word edge.
    public let openRight: Bool
    public let phrase: PhonologicalPhrase
    public let prosody: PhraseProsody
    /// Tone and intonation evidence immediately before the structural edits, including displaced material.
    public let prosodyBeforeConnectedSpeech: PhraseProsody?
    /// The surface words after applying cross-word rules.
    public let syllables: [[SyllableRealization]]
    /// Word-level phones, alignment and projected lexical tones before phrase rules.
    public let wordTraces: [WordRealizationTrace]

    public init(phrase: PhonologicalPhrase, prosody: PhraseProsody, syllables: [[SyllableRealization]],
                wordTraces: [WordRealizationTrace], openRight: Bool = false) {
        self.init(connectedSpeechAlignment: nil, phrase: phrase, prosody: prosody, prosodyBeforeConnectedSpeech: nil, syllables: syllables,
                  wordTraces: wordTraces, openRight: openRight)
    }

    init(connectedSpeechAlignment: ConnectedSpeechAlignment?, phrase: PhonologicalPhrase, prosody: PhraseProsody,
         prosodyBeforeConnectedSpeech: PhraseProsody?, syllables: [[SyllableRealization]],
         wordTraces: [WordRealizationTrace], openRight: Bool) {
        self.connectedSpeechAlignment = connectedSpeechAlignment
        self.openRight = openRight
        self.phrase = phrase
        self.prosody = prosody
        self.prosodyBeforeConnectedSpeech = prosodyBeforeConnectedSpeech
        self.syllables = syllables
        self.wordTraces = wordTraces
    }
}
