/// An already selected grammatical reading with references to its supplied phonological forms.
/// Use distinct reading IDs for readings whose word addresses may be used together.
public struct PreparedGrammaticalReading: Equatable, Identifiable, Sendable {
    public struct Feature: Equatable, Sendable {
        public enum Realization: Equatable, Sendable {
            /// The local ID of the overt occurrence expressing this value on the same grammatical word or form.
            case morpheme(String)
            case unasserted
            case zero
        }

        public enum Value: Equatable, Sendable {
            case inapplicable
            case specified(String)
            case unknown
        }

        public let realization: Realization
        public let value: Value

        public init(value: Value, realization: Realization = .unasserted) {
            self.realization = realization
            self.value = value
        }
    }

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
        public struct LexicalReference: Equatable, Sendable {
            public let cellID: String?
            public let entryID: String
            public let formID: String?
            public let senseID: String?

            public init(entryID: String, formID: String? = nil, senseID: String? = nil) {
                self.init(entryID: entryID, cellID: nil, formID: formID, senseID: senseID)
            }

            private init(entryID: String, cellID: String?, formID: String?, senseID: String?) {
                self.cellID = cellID
                self.entryID = entryID
                self.formID = formID
                self.senseID = senseID
            }
        }

        /// Category IDs and their assignments on this word. Omission leaves a category unasserted.
        public let features: [String: Feature]
        public let id: String
        public let lexicalReference: LexicalReference?

        public init(id: String) {
            self.init(id: id, features: [:])
        }

        private init(id: String, features: [String: Feature], lexicalReference: LexicalReference? = nil) {
            self.features = features
            self.id = id
            self.lexicalReference = lexicalReference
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

public extension PreparedGrammaticalReading.Word {
    static func withFeatures(id: String, features: [String: PreparedGrammaticalReading.Feature]) -> Self {
        Self(id: id, features: features)
    }

    static func withLexicalReference(
        id: String, reference: LexicalReference, features: [String: PreparedGrammaticalReading.Feature] = [:]
    ) -> Self {
        Self(id: id, features: features, lexicalReference: reference)
    }
}

public extension PreparedGrammaticalReading.Word.LexicalReference {
    static func selectingCell(entryID: String, cellID: String, formID: String? = nil, senseID: String? = nil) -> Self {
        Self(entryID: entryID, cellID: cellID, formID: formID, senseID: senseID)
    }
}
