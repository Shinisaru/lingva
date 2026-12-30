/// Explicit evidence supplied for one word occurrence in a clause reading.
public struct UsageContext: Equatable, Sendable {
    public enum Role: String, CaseIterable, Hashable, Sendable {
        case addressee
        case referent
        case speaker
    }

    /// A variety-local label for the number addressed, separate from grammatical agreement.
    public let addresseeCount: String?
    /// Participant IDs local to the supplied clause reading. Roles may share an ID.
    public let participants: [Role: String]
    /// Variety-local labels, each addressed to an explicit discourse role.
    public let politeness: [Role: String]
    public let register: String?

    public init(
        register: String? = nil, addresseeCount: String? = nil,
        participants: [Role: String] = [:], politeness: [Role: String] = [:]
    ) {
        self.addresseeCount = addresseeCount
        self.participants = participants
        self.politeness = politeness
        self.register = register
    }
}
