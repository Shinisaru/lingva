/// A named usage restriction whose local links can share one definition.
public struct UsageRestriction: Equatable, Identifiable, Sendable {
    /// Associates one restriction with an entry or an exact form on that entry.
    public struct Link: Hashable, Sendable {
        public let entryID: String
        /// Omit to apply this link to the entry, including selections of any of its forms.
        public let formID: String?
        public let languageID: Language.ID
        public let restrictionID: String

        public init(languageID: Language.ID, restrictionID: String, entryID: String, formID: String? = nil) {
            self.entryID = entryID
            self.formID = formID
            self.languageID = languageID
            self.restrictionID = restrictionID
        }
    }

    /// One explicitly selected restriction and its context on a word in an interpretation.
    public struct Selection: Equatable, Sendable {
        public let context: UsageContext
        public let restrictionID: String
        public let wordID: String

        public init(restrictionID: String, wordID: String, context: UsageContext) {
            self.context = context
            self.restrictionID = restrictionID
            self.wordID = wordID
        }
    }

    public let id: String
    public let languageID: Language.ID
    public let requirements: [UsageCondition.Requirement]

    public init(id: String, languageID: Language.ID, requirements: [UsageCondition.Requirement]) {
        self.id = id
        self.languageID = languageID
        self.requirements = requirements
    }
}
