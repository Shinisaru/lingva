import Foundation

/// JSONDecoder exposes only one value per key. Inspect the original, syntax-checked JSON
/// so repeated keys cannot silently discard entries from a hand-authored inventory.
enum ConfigurationKeyValidator {
    private struct Container {
        let scope: Scope
        var arrayIndex: Int?
        var keys: Set<String> = []
        var member: String?
    }

    private enum Scope {
        case document, entries, entry, inventory, other, phonology
    }

    static func validate(in bytes: Data) throws {
        // UTF-16/32 JSON necessarily contains zero bytes in its structural characters.
        // An actual zero byte is never legal in UTF-8 JSON, even in a string.
        if bytes.contains(0) {
            throw invalid("this configuration requires UTF-8 JSON")
        }

        var containers: [Container] = []
        var stringStart: Data.Index?
        var escaped = false
        var lastString: ClosedRange<Data.Index>?
        try bytes.indices.forEach { index in
            let byte = bytes[index]
            if let start = stringStart {
                if escaped {
                    escaped = false
                } else if byte == UInt8(ascii: "\\") {
                    escaped = true
                } else if byte == UInt8(ascii: "\"") {
                    lastString = start...index
                    stringStart = nil
                }
                return
            }

            switch byte {
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                let isArray = byte == UInt8(ascii: "[")
                let scope = childScope(of: containers.last, array: isArray)
                containers.append(Container(scope: scope, arrayIndex: isArray ? 0 : nil))
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                _ = containers.popLast()
            case UInt8(ascii: ","):
                if let container = containers.indices.last {
                    containers[container].arrayIndex? += 1
                }
            case UInt8(ascii: "\""):
                stringStart = index
            case UInt8(ascii: ":"):
                // In syntax-checked JSON the string immediately before a colon is an object key.
                guard let lastString, let container = containers.indices.last else { return }
                let key = try decodeKey(in: bytes[lastString])
                if !containers[container].keys.insert(key).inserted {
                    if containers[container].scope == .inventory {
                        throw LanguageConfigurationError.duplicatePhoneme(id: key)
                    }
                    let path = containers.dropLast().compactMap { $0.arrayIndex.map(String.init) ?? $0.member } + [key]
                    throw LanguageConfigurationError.invalidField(
                        languageID: languageID(in: bytes, at: path), path: path,
                        reason: "duplicate configuration field `\(key)`"
                    )
                }
                containers[container].member = key
            default:
                break
            }
        }
        if stringStart != nil {
            throw invalid("unterminated JSON string")
        }
    }

    private static func childScope(of parent: Container?, array: Bool) -> Scope {
        guard let parent else { return .document }
        switch (parent.scope, parent.member, array) {
        case (.document, "data", true): return .entries
        case (.document, "data", false), (.entries, nil, false): return .entry
        case (.entry, "phonology", false): return .phonology
        case (.phonology, "phonemes", false): return .inventory
        default: return .other
        }
    }

    private static func decodeKey(in quoted: Data) throws -> String {
        let contents = quoted.dropFirst().dropLast()
        if contents.contains(UInt8(ascii: "\\")) {
            // Escapes (including surrogate pairs) must resolve just like JSONDecoder's keys.
            return try JSONDecoder().decode(String.self, from: quoted)
        }
        guard let key = String(data: contents, encoding: .utf8) else {
            throw invalid("invalid UTF-8 in configuration key")
        }
        return key
    }

    private static func invalid(_ description: String) -> DecodingError {
        .dataCorrupted(.init(codingPath: [], debugDescription: description))
    }

    /// Look up the variety only on failure. Its ID may occur after the repeated field.
    private static func languageID(in bytes: Data, at path: [String]) -> String? {
        guard path.first == "data",
              let root = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any] else { return nil }
        if let entry = root["data"] as? [String: Any] { return entry["id"] as? String }
        guard let entries = root["data"] as? [[String: Any]], let token = path.dropFirst().first,
              let index = Int(token), entries.indices.contains(index) else { return nil }
        return entries[index]["id"] as? String
    }
}
