public struct LanguageRelation: Codable, Equatable {
    public enum Kind: String, Codable {
        case descendsFrom, dialectOf
    }

    private enum CodingKeys: String, CodingKey {
        case kind, targetLanguageID
    }

    public let kind: Kind
    public let targetLanguageID: String

    public init(kind: Kind, targetLanguageID: String) {
        self.kind = kind
        self.targetLanguageID = targetLanguageID
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        kind = try fields.decode(Kind.self, forKey: .kind)
        targetLanguageID = try fields.decode(String.self, forKey: .targetLanguageID)
    }
}
