/// Authored requirements on a lexical entry or one of its forms in a variety.
public struct UsageCondition: Equatable, Sendable {
    public enum Dimension: Hashable, Sendable {
        case addresseeCount
        case politeness(UsageContext.Role)
        case register
    }

    public struct Requirement: Equatable, Sendable {
        /// Accepted labels in this variety's analysis.
        public let allowedValues: Set<String>
        public let dimension: Dimension

        public init(_ dimension: Dimension, allowedValues: Set<String>) {
            self.allowedValues = allowedValues
            self.dimension = dimension
        }
    }

    public let entryID: String
    /// Omit to apply to every occurrence that selects this entry.
    public let formID: String?
    public let languageID: Language.ID
    public let requirements: [Requirement]

    public init(languageID: Language.ID, entryID: String, formID: String? = nil, requirements: [Requirement]) {
        self.entryID = entryID
        self.formID = formID
        self.languageID = languageID
        self.requirements = requirements
    }
}
