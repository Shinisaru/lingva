import Foundation

/// A variety's writing and its authored correspondences to speech and grammatical readings.
public struct WritingDescription: Equatable, Sendable {
    public struct Link: Equatable, Identifiable, Sendable {
        /// Optional evidence about the contexts in which this spelling is used.
        public let context: String?
        public let grammaticalReadingID: String?
        public let id: String
        public let spellingID: String
        public let spokenFormIDs: [PhonologicalForm.ID]?
        public let systemID: String

        public init(id: String, systemID: String, spellingID: String, spokenFormIDs: [PhonologicalForm.ID]? = nil,
                    grammaticalReadingID: String? = nil, context: String? = nil) {
            self.context = context
            self.grammaticalReadingID = grammaticalReadingID
            self.id = id
            self.spellingID = spellingID
            self.spokenFormIDs = spokenFormIDs
            self.systemID = systemID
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

    public let alignments: [StoredAlignment]
    public let conventions: [SpellingConvention]
    public let languageID: String
    public let links: [Link]
    public let readings: [PreparedGrammaticalReading]
    public let systems: [WritingSystem]

    public init(language: Language, words: WordStructure? = nil, systems: [WritingSystem],
                readings: [PreparedGrammaticalReading] = [], links: [Link] = []) throws {
        self.init(languageID: language.id, systems: systems, readings: readings, links: links)
        try validate(in: language, words: words)
    }

    /// Builds the records for validation together with their decoded language description.
    init(
        languageID: Language.ID, systems: [WritingSystem], readings: [PreparedGrammaticalReading], links: [Link],
        conventions: [SpellingConvention] = [], alignments: [StoredAlignment] = []
    ) {
        self.alignments = alignments
        self.conventions = conventions
        self.languageID = languageID
        self.links = links
        self.readings = readings
        self.systems = systems
    }
}

public extension WritingDescription {
    /// Validates and retains authored spelling declarations and alignments. Reading coverage belongs to the language description.
    static func withSpellingEvidence(
        language: Language, words: WordStructure? = nil, systems: [WritingSystem],
        readings: [PreparedGrammaticalReading] = [], links: [Link] = [],
        wholeFormsByReadingID: [String: [WordStructure.WholeFormCoverage]] = [:],
        conventions: [SpellingConvention] = [], alignments: [StoredAlignment] = []
    ) throws -> Self {
        if !wholeFormsByReadingID.isEmpty {
            let readingIDs = Set(readings.map(\.id))
            if let foreign = wholeFormsByReadingID.keys.filter({ !readingIDs.contains($0) }).min() {
                throw ValidationError(path: ["wholeFormsByReadingID", foreign], reason: "unknown grammatical reading `\(foreign)`")
            }
        }
        let writing = Self(languageID: language.id, systems: systems, readings: readings, links: links,
                           conventions: conventions, alignments: alignments)
        try writing.validate(in: language, words: words, wholeFormsByReadingID: wholeFormsByReadingID)
        return writing
    }

    /// Validates links with the supplied reading coverage. The owning language description stores the coverage.
    static func withWholeFormCoverage(
        language: Language, words: WordStructure, systems: [WritingSystem], readings: [PreparedGrammaticalReading],
        links: [Link] = [], wholeFormsByReadingID: [String: [WordStructure.WholeFormCoverage]]
    ) throws -> Self {
        try withSpellingEvidence(language: language, words: words, systems: systems, readings: readings, links: links,
                                 wholeFormsByReadingID: wholeFormsByReadingID)
    }

    /// Returns every authored association for this spelling. Entries are in declaration order.
    func links(for spellingID: String, in systemID: String) -> [Link] {
        links.filter { $0.systemID == systemID && $0.spellingID == spellingID }
    }

    func links(toReadingID readingID: String) -> [Link] {
        links.filter { $0.grammaticalReadingID == readingID }
    }

    func links(toSpokenForms formIDs: [PhonologicalForm.ID]) -> [Link] {
        links.filter { $0.spokenFormIDs == formIDs }
    }

    /// Uses canonical Unicode equality and returns all matching spellings without removing marks.
    func spellings(matching text: String, in systemID: String) -> [WritingSystem.Spelling] {
        systems.first(where: { $0.id == systemID })?.spellings.filter { $0.text == text } ?? []
    }
}

public extension WritingDescription.ValidationError {
    var errorDescription: String? { "\(path.joined(separator: "/")): \(reason)" }
}
