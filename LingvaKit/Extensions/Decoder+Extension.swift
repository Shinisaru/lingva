import Foundation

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

extension FieldName {
    /// Structural fields and array indices only. Dictionary keys must retain their literal spelling.
    static func indexedPath(_ fields: [String]) -> [Self] {
        fields.map { field in Int(field).map(Self.init(intValue:)) ?? Self(stringValue: field) }
    }
}

extension KeyedDecodingContainer {
    func decodeElements<Element>(
        forKey key: Key, using decode: @escaping (Decoder) throws -> Element
    ) throws -> [Element] {
        try self.decode([ConfiguredElement<Element>].self, forKey: key, configuration: decode).map(\.value)
    }

    func decodeUniqueSet<Element: Decodable & Hashable>(
        of type: Element.Type, forKey key: Key, duplicateDescription: String? = nil,
        using decode: @escaping (Decoder) throws -> Element = Element.init(from:)
    ) throws -> Set<Element> {
        let entries = try decodeElements(forKey: key, using: decode)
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

/// Lets an array element validate language-specific references using its original coding path.
private struct ConfiguredElement<Value>: DecodableWithConfiguration {
    let value: Value

    init(from decoder: Decoder, configuration: (Decoder) throws -> Value) throws {
        value = try configuration(decoder)
    }
}
