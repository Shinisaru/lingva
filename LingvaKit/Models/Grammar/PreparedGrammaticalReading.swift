/// An already selected grammatical reading with references to its supplied phonological forms.
/// Use distinct reading IDs for readings whose word addresses may be used together.
public struct PreparedGrammaticalReading: Equatable, Identifiable, Sendable {
    public struct MorphemeOccurrence: Equatable, Identifiable, Sendable {
        public let grammaticalWordID: String
        public let id: String
        public let morphemeID: String
        public let prosodicHost: WordAddress?
        public let spans: [Span]

        public init(id: String, morphemeID: String, grammaticalWordID: String, spans: [Span], prosodicHost: WordAddress? = nil) {
            self.grammaticalWordID = grammaticalWordID
            self.id = id
            self.morphemeID = morphemeID
            self.prosodicHost = prosodicHost
            self.spans = spans
        }
    }

    public struct Span: Equatable, Sendable {
        /// Half-open input offsets counting onset, nucleus and coda in syllable order.
        public let segments: Range<Int>
        /// The zero-based occurrence index in the supplied phrase.
        public let wordIndex: Int

        public init(wordIndex: Int, segments: Range<Int>) {
            self.segments = segments
            self.wordIndex = wordIndex
        }
    }

    public struct Word: Equatable, Identifiable, Sendable {
        public let id: String

        public init(id: String) {
            self.id = id
        }
    }

    public struct WordAddress: Equatable, Sendable {
        public let readingID: String
        /// The zero-based phonological word occurrence index within the named reading.
        public let wordIndex: Int

        public init(readingID: String, wordIndex: Int) {
            self.readingID = readingID
            self.wordIndex = wordIndex
        }
    }

    public let id: String
    public let languageID: String
    public let morphemes: [MorphemeOccurrence]
    public let phrase: PhonologicalPhrase
    public let words: [Word]

    public init(id: String, languageID: String, phrase: PhonologicalPhrase, words: [Word], morphemes: [MorphemeOccurrence]) {
        self.id = id
        self.languageID = languageID
        self.morphemes = morphemes
        self.phrase = phrase
        self.words = words
    }
}
