/// The selected restriction, its applicable links and the lexical and contextual evidence for one occurrence.
public struct UsageRestrictionCheck: Equatable, Sendable {
    public let check: UsageCheck
    /// Applicable links in declaration order. The selected restriction is evaluated once.
    public let links: [UsageRestriction.Link]
    public let restriction: UsageRestriction

    public init(restriction: UsageRestriction, links: [UsageRestriction.Link], check: UsageCheck) {
        self.check = check
        self.links = links
        self.restriction = restriction
    }
}
