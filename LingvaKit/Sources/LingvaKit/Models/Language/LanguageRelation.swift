public struct LanguageRelation: Codable, Equatable {
    public enum Kind: String, Codable {
        case descendsFrom, dialectOf
    }

    public let kind: Kind
    public let targetLanguageID: String

    public init(kind: Kind, targetLanguageID: String) {
        self.kind = kind
        self.targetLanguageID = targetLanguageID
    }
}
