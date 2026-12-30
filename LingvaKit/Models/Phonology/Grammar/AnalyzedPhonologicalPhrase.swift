import Foundation

/// A phrase with supplied grammatical occurrences covering its input segments.
public struct AnalyzedPhonologicalPhrase: Equatable, Sendable {
    public struct MorphemeOccurrence: Equatable, Sendable {
        /// Identifies the grammatical word occurrence within this analysis.
        public let grammaticalWordID: String
        /// Identifies a morpheme in the grammar. Several occurrences can share this ID.
        public let morphemeID: String
        /// Index of the phonological word hosting this occurrence, when the analysis asserts a host.
        public let prosodicHost: Int?
        /// The occurrence's own segmental material in phrase order. It may be discontinuous.
        public let spans: [Span]

        public init(grammaticalWordID: String, morphemeID: String, prosodicHost: Int? = nil, spans: [Span]) {
            self.grammaticalWordID = grammaticalWordID
            self.morphemeID = morphemeID
            self.prosodicHost = prosodicHost
            self.spans = spans
        }
    }

    public struct Span: Equatable, Sendable {
        /// Zero-based input offsets through the word's onsets, nuclei and codas in syllable order.
        public let segments: Range<Int>
        public let wordIndex: Int

        public init(wordIndex: Int, segments: Range<Int>) {
            self.segments = segments
            self.wordIndex = wordIndex
        }
    }

    public struct ValidationError: Equatable, LocalizedError {
        public let path: [String]
        public let reason: String

        public init(path: [String], reason: String) {
            self.path = path
            self.reason = reason
        }
    }

    /// Offsets in this array identify occurrences. Each first span follows the previous occurrence's first span.
    public let morphemes: [MorphemeOccurrence]
    public let phrase: PhonologicalPhrase

    public init(phrase: PhonologicalPhrase, morphemes: [MorphemeOccurrence]) throws {
        if morphemes.isEmpty {
            throw ValidationError(path: ["morphemes"], reason: "a phrase analysis requires morpheme occurrences")
        }
        try morphemes.enumerated().forEach { index, morpheme in
            let path = ["morphemes", String(index)]
            if morpheme.grammaticalWordID.isEmpty {
                throw ValidationError(path: path + ["grammaticalWordID"], reason: "empty grammatical word ID")
            }
            if morpheme.morphemeID.isEmpty {
                throw ValidationError(path: path + ["morphemeID"], reason: "empty morpheme ID")
            }
            if let host = morpheme.prosodicHost, !phrase.forms.indices.contains(host) {
                throw ValidationError(path: path + ["prosodicHost"], reason: "prosodic host is outside the phrase")
            }
            try Self.validate(morpheme.spans, wordIndices: phrase.forms.indices, path: path + ["spans"])
            if index > 0 && !Self.precedes(morphemes[index - 1].spans[0], morpheme.spans[0]) {
                throw ValidationError(path: path + ["spans", "0"], reason: "morpheme occurrences must follow input order")
            }
        }
        self.morphemes = morphemes
        self.phrase = phrase
    }
}

extension AnalyzedPhonologicalPhrase {
    /// Checks ownership in the supplied order. The caller validates span shape and word indices first.
    static func detailedSegmentOwners(in forms: [PhonologicalForm], morphemes: [MorphemeOccurrence]) throws -> [[Int?]] {
        var owners = forms.map { form in
            Array<Int?>(repeating: nil, count: form.syllables.reduce(0) { count, syllable in
                count + syllable.onset.count + syllable.nucleus.count + syllable.coda.count
            })
        }
        try morphemes.enumerated().forEach { morphemeIndex, morpheme in
            try morpheme.spans.enumerated().forEach { spanIndex, span in
                let path = ["morphemes", String(morphemeIndex), "spans", String(spanIndex), "segments"]
                if span.segments.upperBound > owners[span.wordIndex].count {
                    throw ValidationError(path: path, reason: "span extends past the input segments of word \(span.wordIndex)")
                }
                try span.segments.forEach { segment in
                    if owners[span.wordIndex][segment] != nil {
                        throw ValidationError(path: path, reason: "word \(span.wordIndex) segment \(segment) already has an owner")
                    }
                    owners[span.wordIndex][segment] = morphemeIndex
                }
            }
        }
        return owners
    }

    static func segmentOwners(in forms: [PhonologicalForm], morphemes: [MorphemeOccurrence]) throws -> [[Int]] {
        let owners = try detailedSegmentOwners(in: forms, morphemes: morphemes)
        return try owners.enumerated().map { word, segments in
            try segments.enumerated().map { segment, owner in
                guard let owner else {
                    throw ValidationError(path: ["forms", String(word), "segments", String(segment)], reason: "input segment has no morpheme owner")
                }
                return owner
            }
        }
    }

    /// The morpheme occurrence index for each underlying segment of each resolved word.
    func segmentOwners(in forms: [PhonologicalForm]) throws -> [[Int]] {
        if forms.map(\.id) != phrase.forms {
            throw ValidationError(path: ["forms"], reason: "resolved forms do not match the phrase's form references")
        }
        return try Self.segmentOwners(in: forms, morphemes: morphemes)
    }
}

private extension AnalyzedPhonologicalPhrase {
    static func precedes(_ left: Span, _ right: Span) -> Bool {
        (left.wordIndex, left.segments.lowerBound) < (right.wordIndex, right.segments.lowerBound)
    }

    static func validate(_ spans: [Span], wordIndices: Range<Int>, path: [String]) throws {
        if spans.isEmpty {
            throw ValidationError(path: path, reason: "a morpheme occurrence requires a segment span")
        }
        try spans.enumerated().forEach { index, span in
            let row = path + [String(index)]
            if !wordIndices.contains(span.wordIndex) {
                throw ValidationError(path: row + ["wordIndex"], reason: "span word is outside the phrase")
            }
            if span.segments.lowerBound < 0 || span.segments.isEmpty {
                throw ValidationError(path: row + ["segments"], reason: "span must cover a nonempty range of input segments")
            }
            if index > 0 && !precedes(spans[index - 1], span) {
                throw ValidationError(path: row, reason: "spans must follow input order")
            }
        }
    }
}

public extension AnalyzedPhonologicalPhrase.ValidationError {
    var errorDescription: String? { "\(path.joined(separator: "/")): \(reason)" }
}
