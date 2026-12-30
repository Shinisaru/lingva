public extension LanguageDescription {
    struct DictionaryEntryInspection: Equatable, Sendable {
        public let directBase: WordEntry?
        public let directDerivatives: [WordEntry]
        public let entry: WordEntry
        public let languageID: Language.ID
        public let spellings: [DictionarySpellingMatch]
        public let uses: [DictionaryWordUse]

        public init(
            languageID: Language.ID, entry: WordEntry, directBase: WordEntry?, directDerivatives: [WordEntry],
            uses: [DictionaryWordUse], spellings: [DictionarySpellingMatch]
        ) {
            self.directBase = directBase
            self.directDerivatives = directDerivatives
            self.entry = entry
            self.languageID = languageID
            self.spellings = spellings
            self.uses = uses
        }
    }

    /// An exact spoken sequence recorded on a lexical form, without selecting a reading.
    struct DictionaryFormMatch: Equatable, Sendable {
        public let candidateCells: [WordEntry.ParadigmCell]?
        public let candidateSenses: [WordEntry.Sense]
        public let entryID: String
        public let form: WordForm

        public init(entryID: String, form: WordForm, candidateCells: [WordEntry.ParadigmCell]?, candidateSenses: [WordEntry.Sense]) {
            self.candidateCells = candidateCells
            self.candidateSenses = candidateSenses
            self.entryID = entryID
            self.form = form
        }
    }

    struct DictionaryReadingMatch: Equatable, Sendable {
        public let reading: PreparedGrammaticalReading
        /// Resolved lexical references in authored grammatical word order.
        public let uses: [DictionaryWordUse]

        public init(reading: PreparedGrammaticalReading, uses: [DictionaryWordUse]) {
            self.reading = reading
            self.uses = uses
        }
    }

    enum DictionarySenseEvidence: Equatable, Sendable {
        case candidates([WordEntry.Sense])
        case selected(WordEntry.Sense)
    }

    /// Authored system-wide alternatives and restrictions, with exceptions scoped to one link.
    struct DictionarySpellingConvention: Equatable, Sendable {
        public let alternatives: [WritingDescription.SpellingConvention.Alternative]
        public let conditions: [String: String]
        public let entryIDs: Set<String>?
        public let exceptions: [WritingDescription.SpellingConvention.Exception]
        public let id: String
        public let languageID: Language.ID
        public let systemID: String

        public init(
            id: String, languageID: Language.ID, systemID: String, entryIDs: Set<String>?, conditions: [String: String],
            alternatives: [WritingDescription.SpellingConvention.Alternative], exceptions: [WritingDescription.SpellingConvention.Exception]
        ) {
            self.alternatives = alternatives
            self.conditions = conditions
            self.entryIDs = entryIDs
            self.exceptions = exceptions
            self.id = id
            self.languageID = languageID
            self.systemID = systemID
        }
    }

    struct DictionarySpellingLink: Equatable, Sendable {
        public enum Scope: Equatable, Sendable {
            case form
            case reading
            case speechOnly
        }

        /// Stored alignments in authored order. Entry inspection limits reading targets to its word uses.
        public let alignments: [WritingDescription.StoredAlignment]
        /// Stored declarations in this link's writing system. Applicability requires a separate context check.
        public let conventions: [DictionarySpellingConvention]
        public let link: WritingDescription.Link
        public let reading: DictionaryReadingMatch?
        public let scope: Scope

        public init(link: WritingDescription.Link, reading: DictionaryReadingMatch?, scope: Scope) {
            self.init(link: link, reading: reading, scope: scope, alignments: [], conventions: [])
        }

        private init(
            link: WritingDescription.Link, reading: DictionaryReadingMatch?, scope: Scope,
            alignments: [WritingDescription.StoredAlignment], conventions: [DictionarySpellingConvention]
        ) {
            self.alignments = alignments
            self.conventions = conventions
            self.link = link
            self.reading = reading
            self.scope = scope
        }
    }

    struct DictionarySpellingMatch: Equatable, Sendable {
        public let direction: WritingSystem.Direction?
        public let languageID: Language.ID
        public let links: [DictionarySpellingLink]
        public let spelling: WritingSystem.Spelling
        public let systemID: String

        public init(
            languageID: Language.ID, systemID: String, direction: WritingSystem.Direction?, spelling: WritingSystem.Spelling,
            links: [DictionarySpellingLink]
        ) {
            self.direction = direction
            self.languageID = languageID
            self.links = links
            self.spelling = spelling
            self.systemID = systemID
        }
    }

    struct DictionarySpokenLookup: Equatable, Sendable {
        public let forms: [DictionaryFormMatch]
        public let languageID: Language.ID
        public let readings: [DictionaryReadingMatch]
        public let spellings: [DictionarySpellingMatch]

        public init(
            languageID: Language.ID, forms: [DictionaryFormMatch], readings: [DictionaryReadingMatch], spellings: [DictionarySpellingMatch]
        ) {
            self.forms = forms
            self.languageID = languageID
            self.readings = readings
            self.spellings = spellings
        }
    }

    struct DictionaryWordUse: Equatable, Sendable {
        public let cell: WordEntry.ParadigmCell?
        public let entryID: String
        public let form: WordForm?
        public let morphemes: [PreparedGrammaticalReading.MorphemeOccurrence]
        public let readingID: String
        public let senses: DictionarySenseEvidence
        public let wholeForm: WordStructure.WholeFormCoverage?
        public let word: PreparedGrammaticalReading.Word

        public init(
            entryID: String, readingID: String, word: PreparedGrammaticalReading.Word, form: WordForm?, cell: WordEntry.ParadigmCell?,
            senses: DictionarySenseEvidence, morphemes: [PreparedGrammaticalReading.MorphemeOccurrence],
            wholeForm: WordStructure.WholeFormCoverage?
        ) {
            self.cell = cell
            self.entryID = entryID
            self.form = form
            self.morphemes = morphemes
            self.readingID = readingID
            self.senses = senses
            self.wholeForm = wholeForm
            self.word = word
        }
    }
}

public extension LanguageDescription.DictionarySpellingLink {
    static func withSpellingEvidence(
        link: WritingDescription.Link, reading: LanguageDescription.DictionaryReadingMatch?, scope: Scope,
        alignments: [WritingDescription.StoredAlignment], conventions: [LanguageDescription.DictionarySpellingConvention]
    ) -> Self {
        Self(link: link, reading: reading, scope: scope, alignments: alignments, conventions: conventions)
    }

    /// The stored alignment visible on this result for the specified target. An omitted unit has no group.
    func alignment(for target: WritingDescription.StoredAlignment.Target) -> WritingDescription.SpellingAlignment? {
        alignments.first { $0.target == target }?.alignment
    }

    /// Uses the explicit speech target when supplied, otherwise the linked reading's full spoken sequence.
    var spokenFormIDs: [PhonologicalForm.ID]? { link.spokenFormIDs ?? reading?.reading.phrase.forms }
}
