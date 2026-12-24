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
    let intValue: Int?
    let stringValue: String

    init(intValue: Int) {
        self.intValue = intValue
        self.stringValue = "Index \(intValue)"
    }

    init(stringValue: String) {
        self.intValue = nil
        self.stringValue = stringValue
    }
}

extension KeyedDecodingContainer {
    func decodeUniqueSet<Element: Decodable & Hashable>(
        of type: Element.Type, forKey key: Key, duplicateDescription: String? = nil
    ) throws -> Set<Element> {
        let entries = try decode([Element].self, forKey: key)
        return try entries.enumerated().reduce(into: Set<Element>()) { values, entry in
            let (index, value) = entry
            if !values.insert(value).inserted {
                throw DecodingError.dataCorrupted(.init(
                    codingPath: codingPath + [key, FieldName(intValue: index)],
                    debugDescription: duplicateDescription ?? "duplicate value `\(value)` in \(key.stringValue)"
                ))
            }
        }
    }
}
