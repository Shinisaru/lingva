extension Decoder {
    /// A typed keyed container normally hides unrecognized fields from allKeys.
    func strictContainer<Key: CodingKey>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> {
        let fields = try container(keyedBy: FieldName.self)
        for field in fields.allKeys where Key(stringValue: field.stringValue) == nil {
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
