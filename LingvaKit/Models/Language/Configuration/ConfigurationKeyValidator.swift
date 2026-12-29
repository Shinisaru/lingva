import Foundation

/// Inspect the syntax-checked JSON for information JSONDecoder can discard during decoding.
enum ConfigurationKeyValidator {
    private struct Container {
        let scope: Scope
        var arrayIndex: Int?
        var keys: Set<String> = []
        var member: String?
    }

    private struct RevisionIssue {
        let path: [String]
        let reason: String
        let token: Range<Data.Index>
    }

    private enum Scope {
        case catalogUsage, description, document, entries, entry, grammar, inventory, other, phonology, words
    }

    static func validate(in data: Data, version: Int) throws {
        let bytes = try utf8Bytes(in: data, version: version)
        var containers: [Container] = []
        var stringStart: Data.Index?
        var escaped = false
        var lastString: ClosedRange<Data.Index>?
        var revisionIssue: RevisionIssue?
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
                    let reason = containers[container].scope == .inventory
                        ? LanguageConfigurationError.duplicatePhoneme(id: key).message : "duplicate configuration field `\(key)`"
                    let path = containers.dropLast().compactMap { $0.arrayIndex.map(String.init) ?? $0.member } + [key]
                    throw LanguageConfigurationError.invalidField(
                        languageID: languageID(in: bytes, at: path), path: path, reason: reason
                    )
                }
                containers[container].member = key
                if version >= LanguageConfiguration.grammarPersistenceVersion, revisionIssue == nil,
                   containers[container].scope == .catalogUsage, key == "builtInRevision",
                   let issue = invalidRevision(in: bytes, after: index) {
                    let path = containers.dropLast().compactMap { $0.arrayIndex.map(String.init) ?? $0.member } + [key]
                    revisionIssue = RevisionIssue(path: path, reason: issue.reason, token: issue.token)
                }
            default:
                break
            }
        }
        if stringStart != nil {
            throw invalid("unterminated JSON string")
        }
        if let revisionIssue {
            // A number outside Foundation's range must not prevent finding the entry ID.
            var diagnosticBytes = bytes
            diagnosticBytes.replaceSubrange(revisionIssue.token, with: [UInt8(ascii: "0")])
            throw LanguageConfigurationError.invalidField(
                languageID: languageID(in: diagnosticBytes, at: revisionIssue.path),
                path: revisionIssue.path, reason: revisionIssue.reason
            )
        }
    }

    private static func childScope(of parent: Container?, array: Bool) -> Scope {
        guard let parent else { return .document }
        switch (parent.scope, parent.member, array) {
        case (.document, "data", true): return .entries
        case (.document, "data", false), (.entries, nil, false): return .entry
        case (.entry, "description", false): return .description
        case (.entry, "phonology", false): return .phonology
        case (.description, "words", false): return .words
        case (.words, "grammar", false): return .grammar
        case (.grammar, "catalogUsage", false): return .catalogUsage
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

    /// Revision numbers are integer tokens. Check their original spelling before
    /// Foundation can round a fractional number or lose the path on integer overflow.
    private static func invalidRevision(in bytes: Data, after colon: Data.Index) -> (reason: String, token: Range<Data.Index>)? {
        let value = bytes[bytes.index(after: colon)...].drop { [0x20, 0x09, 0x0A, 0x0D].contains($0) }
        let token = value.prefix {
            switch $0 {
            case UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "-"), UInt8(ascii: "+"),
                 UInt8(ascii: "."), UInt8(ascii: "e"), UInt8(ascii: "E"): return true
            default: return false
            }
        }
        if token.isEmpty { return nil } // Structural decoding handles other JSON types.
        if token.contains(where: { [UInt8(ascii: "."), UInt8(ascii: "e"), UInt8(ascii: "E")].contains($0) }) {
            return ("built-in catalog revision must be an integer token", token.startIndex..<token.endIndex)
        }
        if Int(String(decoding: token, as: UTF8.self)) == nil {
            return ("unsupported built-in catalog revision outside the integer range", token.startIndex..<token.endIndex)
        }
        return nil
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

    /// Version 1 was decoded directly by JSONDecoder, which also accepts UTF-16 and UTF-32.
    /// Transcode the original text so duplicate keys and their escape sequences survive inspection.
    private static func utf8Bytes(in data: Data, version: Int) throws -> Data {
        guard data.contains(0) else { return data }
        guard version == 1, data.count >= 4 else { throw invalid("this configuration requires UTF-8 JSON") }
        let encoding: String.Encoding
        switch (data[0], data[1], data[2], data[3]) {
        case (0, 0, _, _): encoding = .utf32BigEndian
        case (_, _, 0, 0): encoding = .utf32LittleEndian
        case (0, _, _, _), (0xFE, 0xFF, _, _): encoding = .utf16BigEndian
        default: encoding = .utf16LittleEndian
        }
        guard let text = String(data: data, encoding: encoding) else { throw invalid("invalid configuration encoding") }
        return Data(text.utf8)
    }
}
