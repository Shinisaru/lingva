public struct LanguageRelation: Codable, Equatable {
    public enum Kind: String, Codable {
        case descendsFrom, dialectOf
    }

    private enum CodingKeys: String, CodingKey {
        case convertedTargetLanguageID = "targetLanguageId"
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
        let targetKey: CodingKeys
        if fields.contains(.convertedTargetLanguageID) {
            if decoder.userInfo[.languageConfigurationVersion] != nil || fields.contains(.targetLanguageID) {
                throw DecodingError.dataCorruptedError(forKey: .convertedTargetLanguageID, in: fields,
                                                       debugDescription: "unexpected targetLanguageId field")
            }
            targetKey = .convertedTargetLanguageID
        } else {
            targetKey = .targetLanguageID
        }
        kind = try fields.decode(Kind.self, forKey: .kind)
        targetLanguageID = try fields.decode(String.self, forKey: targetKey)
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(kind, forKey: .kind)
        try fields.encode(targetLanguageID, forKey: .targetLanguageID)
    }
}
