import Foundation

/// JSONDecoder exposes only one value per key. Inspect the original, syntax-checked JSON
/// so repeated keys cannot silently discard entries from a hand-authored inventory.
enum ConfigurationKeyValidator {
    private struct Container {
        let scope: Scope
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
            throw invalid("configuration schema version 2 requires UTF-8 JSON")
        }

        var containers: [Container] = []
        var cursor = bytes.startIndex
        while cursor < bytes.endIndex {
            let start = cursor
            let byte = bytes[cursor]
            cursor += 1
            switch byte {
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                let scope = childScope(of: containers.last, array: byte == UInt8(ascii: "["))
                containers.append(Container(scope: scope))
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                _ = containers.popLast()
            case UInt8(ascii: "\""):
                let end = try endOfString(in: bytes, from: cursor)
                cursor = end
                while cursor < bytes.endIndex, [9, 10, 13, 32].contains(bytes[cursor]) {
                    cursor += 1
                }
                guard cursor < bytes.endIndex, bytes[cursor] == UInt8(ascii: ":"),
                      let index = containers.indices.last else { continue }

                let key = try decodeKey(in: bytes[start..<end])
                guard containers[index].keys.insert(key).inserted else {
                    if containers[index].scope == .inventory {
                        throw LanguageConfigurationError.duplicatePhoneme(id: key)
                    }
                    throw invalid("duplicate configuration field `\(key)`")
                }
                containers[index].member = key
            default:
                continue
            }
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

    /// Returns the index immediately following the closing quote.
    private static func endOfString(in bytes: Data, from start: Int) throws -> Int {
        var index = start
        while index < bytes.endIndex {
            let byte = bytes[index]
            index += 1
            if byte == UInt8(ascii: "\"") {
                return index
            }
            if byte == UInt8(ascii: "\\"), index < bytes.endIndex {
                index += 1
            }
        }
        throw invalid("unterminated JSON string")
    }

    private static func invalid(_ description: String) -> DecodingError {
        .dataCorrupted(.init(codingPath: [], debugDescription: description))
    }
}
