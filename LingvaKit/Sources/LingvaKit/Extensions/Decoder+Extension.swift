extension Decoder {
    /// A typed keyed container normally hides unrecognized fields from allKeys.
    func strictContainer<Key: CodingKey>(
        keyedBy type: Key.Type, allowingAdditionalKeys: Set<String> = []
    ) throws -> KeyedDecodingContainer<Key> {
        let fields = try container(keyedBy: FieldName.self)
        if let field = fields.allKeys.first(where: {
            Key(stringValue: $0.stringValue) == nil && !allowingAdditionalKeys.contains($0.stringValue)
        }) {
            throw DecodingError.dataCorruptedError(
                forKey: field, in: fields, debugDescription: "unknown field `\(field.stringValue)`"
            )
        }
        return try container(keyedBy: type)
    }
}

struct FieldName: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }

    init(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        return nil
    }
}
