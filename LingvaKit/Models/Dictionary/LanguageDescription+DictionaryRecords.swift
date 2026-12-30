public extension LanguageDescription {
    struct DictionaryEntryInspection: Equatable, Sendable {
        public let directBase: WordEntry?
        public let directDerivatives: [WordEntry]
        public let entry: WordEntry
        /// Declarations naming this entry as a component, including declarations without a recorded use.
        public let expressions: [DictionaryExpressionInspection]
        public let languageID: Language.ID
        public let spellings: [DictionarySpellingMatch]
        /// All supplied links to this entry, in authored link order.
        public let usageLinks: [DictionaryUsageLink]
        public let uses: [DictionaryWordUse]

        public init(
            languageID: Language.ID, entry: WordEntry, directBase: WordEntry?, directDerivatives: [WordEntry],
            uses: [DictionaryWordUse], spellings: [DictionarySpellingMatch]
        ) {
            self.init(languageID: languageID, entry: entry, directBase: directBase, directDerivatives: directDerivatives,
                      uses: uses, spellings: spellings, expressions: [], usageLinks: [])
        }

        private init(
            languageID: Language.ID, entry: WordEntry, directBase: WordEntry?, directDerivatives: [WordEntry],
            uses: [DictionaryWordUse], spellings: [DictionarySpellingMatch], expressions: [DictionaryExpressionInspection],
            usageLinks: [DictionaryUsageLink]
        ) {
            self.directBase = directBase
            self.directDerivatives = directDerivatives
            self.entry = entry
            self.expressions = expressions
            self.languageID = languageID
            self.spellings = spellings
            self.usageLinks = usageLinks
            self.uses = uses
        }
    }

    struct DictionaryExpressionInspection: Equatable, Sendable {
        public let declaration: MultiwordExpression
        /// Explicit uses in interpretation order, then use order within each interpretation.
        public let uses: [DictionaryExpressionUse]

        public init(declaration: MultiwordExpression, uses: [DictionaryExpressionUse]) {
            self.declaration = declaration
            self.uses = uses
        }
    }

    struct DictionaryExpressionUse: Equatable, Sendable {
        /// Lexical evidence for the selected component words in the expression's component declaration order.
        public let componentUses: [DictionaryWordUse]
        /// Events explicitly bound to this use in this clause, in saved binding order.
        public let eventMeanings: [EventMeaning]
        /// Zero-based position in the description's clause interpretations.
        public let interpretationIndex: Int
        public let readingID: String
        public let resolvedUse: MultiwordExpression.ResolvedUse

        public init(
            readingID: String, interpretationIndex: Int, resolvedUse: MultiwordExpression.ResolvedUse,
            componentUses: [DictionaryWordUse], eventMeanings: [EventMeaning]
        ) {
            self.componentUses = componentUses
            self.eventMeanings = eventMeanings
            self.interpretationIndex = interpretationIndex
            self.readingID = readingID
            self.resolvedUse = resolvedUse
        }
    }

    /// An exact spoken sequence recorded on a lexical form, without selecting a reading.
    struct DictionaryFormMatch: Equatable, Sendable {
        public let candidateCells: [WordEntry.ParadigmCell]?
        public let candidateSenses: [WordEntry.Sense]
        public let entryID: String
        public let form: WordForm
        /// Links to this candidate's entry and exact form, in authored link order.
        public let usageLinks: [DictionaryUsageLink]

        public init(entryID: String, form: WordForm, candidateCells: [WordEntry.ParadigmCell]?, candidateSenses: [WordEntry.Sense]) {
            self.init(entryID: entryID, form: form, candidateCells: candidateCells, candidateSenses: candidateSenses, usageLinks: [])
        }

        private init(
            entryID: String, form: WordForm, candidateCells: [WordEntry.ParadigmCell]?,
            candidateSenses: [WordEntry.Sense], usageLinks: [DictionaryUsageLink]
        ) {
            self.candidateCells = candidateCells
            self.candidateSenses = candidateSenses
            self.entryID = entryID
            self.form = form
            self.usageLinks = usageLinks
        }
    }

    struct DictionaryReadingMatch: Equatable, Sendable {
        /// Explicit expression uses in interpretation order, then use order within each interpretation.
        public let expressionUses: [DictionaryExpressionUse]
        public let reading: PreparedGrammaticalReading
        /// Resolved lexical references in authored grammatical word order.
        public let uses: [DictionaryWordUse]

        public init(reading: PreparedGrammaticalReading, uses: [DictionaryWordUse]) {
            self.init(reading: reading, uses: uses, expressionUses: [])
        }

        private init(reading: PreparedGrammaticalReading, uses: [DictionaryWordUse], expressionUses: [DictionaryExpressionUse]) {
            self.expressionUses = expressionUses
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

    /// The authored link and the supplied definition it names.
    struct DictionaryUsageLink: Equatable, Sendable {
        public let link: UsageRestriction.Link
        public let restriction: UsageRestriction

        public init(link: UsageRestriction.Link, restriction: UsageRestriction) {
            self.link = link
            self.restriction = restriction
        }
    }

    struct DictionaryWordUse: Equatable, Sendable {
        public let cell: WordEntry.ParadigmCell?
        public let entryID: String
        public let form: WordForm?
        public let morphemes: [PreparedGrammaticalReading.MorphemeOccurrence]
        public let readingID: String
        public let senses: DictionarySenseEvidence
        /// Links to the selected entry and any explicitly selected form, in authored link order.
        public let usageLinks: [DictionaryUsageLink]
        public let wholeForm: WordStructure.WholeFormCoverage?
        public let word: PreparedGrammaticalReading.Word

        public init(
            entryID: String, readingID: String, word: PreparedGrammaticalReading.Word, form: WordForm?, cell: WordEntry.ParadigmCell?,
            senses: DictionarySenseEvidence, morphemes: [PreparedGrammaticalReading.MorphemeOccurrence],
            wholeForm: WordStructure.WholeFormCoverage?
        ) {
            self.init(entryID: entryID, readingID: readingID, word: word, form: form, cell: cell, senses: senses,
                      morphemes: morphemes, wholeForm: wholeForm, usageLinks: [])
        }

        private init(
            entryID: String, readingID: String, word: PreparedGrammaticalReading.Word, form: WordForm?, cell: WordEntry.ParadigmCell?,
            senses: DictionarySenseEvidence, morphemes: [PreparedGrammaticalReading.MorphemeOccurrence],
            wholeForm: WordStructure.WholeFormCoverage?, usageLinks: [DictionaryUsageLink]
        ) {
            self.cell = cell
            self.entryID = entryID
            self.form = form
            self.morphemes = morphemes
            self.readingID = readingID
            self.senses = senses
            self.usageLinks = usageLinks
            self.wholeForm = wholeForm
            self.word = word
        }
    }
}

public extension LanguageDescription.DictionaryEntryInspection {
    /// Returns both scopes for a known form, or nil if that form is absent from this entry.
    func usageLinks(forFormID formID: String) -> [LanguageDescription.DictionaryUsageLink]? {
        guard entry.forms.contains(where: { $0.id == formID }) else { return nil }
        return usageLinks.filter { $0.includes(formID: formID) }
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

extension LanguageDescription.DictionaryEntryInspection {
    static func withEvidence(
        languageID: Language.ID, entry: WordEntry, directBase: WordEntry?, directDerivatives: [WordEntry],
        uses: [LanguageDescription.DictionaryWordUse], spellings: [LanguageDescription.DictionarySpellingMatch],
        expressions: [LanguageDescription.DictionaryExpressionInspection], usageLinks: [LanguageDescription.DictionaryUsageLink]
    ) -> Self {
        Self(languageID: languageID, entry: entry, directBase: directBase, directDerivatives: directDerivatives,
             uses: uses, spellings: spellings, expressions: expressions, usageLinks: usageLinks)
    }
}

extension LanguageDescription.DictionaryFormMatch {
    static func withUsageLinks(
        entryID: String, form: WordForm, candidateCells: [WordEntry.ParadigmCell]?,
        candidateSenses: [WordEntry.Sense], usageLinks: [LanguageDescription.DictionaryUsageLink]
    ) -> Self {
        Self(entryID: entryID, form: form, candidateCells: candidateCells, candidateSenses: candidateSenses, usageLinks: usageLinks)
    }
}

extension LanguageDescription.DictionaryReadingMatch {
    static func withExpressionUses(
        reading: PreparedGrammaticalReading, uses: [LanguageDescription.DictionaryWordUse],
        expressionUses: [LanguageDescription.DictionaryExpressionUse]
    ) -> Self {
        Self(reading: reading, uses: uses, expressionUses: expressionUses)
    }
}

extension LanguageDescription.DictionaryUsageLink {
    /// The caller has already restricted the candidates to one entry.
    func includes(formID: String?) -> Bool {
        link.formID == nil || link.formID == formID
    }
}

extension LanguageDescription.DictionaryWordUse {
    static func withUsageLinks(
        entryID: String, readingID: String, word: PreparedGrammaticalReading.Word, form: WordForm?, cell: WordEntry.ParadigmCell?,
        senses: LanguageDescription.DictionarySenseEvidence, morphemes: [PreparedGrammaticalReading.MorphemeOccurrence],
        wholeForm: WordStructure.WholeFormCoverage?, usageLinks: [LanguageDescription.DictionaryUsageLink]
    ) -> Self {
        Self(entryID: entryID, readingID: readingID, word: word, form: form, cell: cell, senses: senses,
             morphemes: morphemes, wholeForm: wholeForm, usageLinks: usageLinks)
    }
}
