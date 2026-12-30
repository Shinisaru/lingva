import Foundation

/// Inspect configuration JSON for information JSONDecoder can discard during decoding.
enum ConfigurationKeyValidator {
    private struct Container {
        let scope: Scope
        var arrayIndex: Int?
        var keys: Set<String> = []
        var member: String?
    }

    private struct Document: Decodable {
        init(from decoder: Decoder) throws {
            _ = try decoder.container(keyedBy: FieldName.self)
        }
    }

    private struct EntryOwner: DecodableWithConfiguration {
        private enum CodingKeys: String, CodingKey {
            case data, id
        }

        let id: String?

        init(from decoder: Decoder, configuration index: Int?) throws {
            let root = try decoder.container(keyedBy: CodingKeys.self)
            if let single = try? root.nestedContainer(keyedBy: CodingKeys.self, forKey: .data) {
                id = try single.decodeIfPresent(String.self, forKey: .id)
                return
            }
            guard let index, index >= 0 else {
                id = nil
                return
            }
            var entries = try root.nestedUnkeyedContainer(forKey: .data)
            try (0..<index).forEach { _ in
                _ = try entries.superDecoder()
            }
            let entry = try entries.nestedContainer(keyedBy: CodingKeys.self)
            id = try entry.decodeIfPresent(String.self, forKey: .id)
        }
    }

    private struct FieldIssue {
        let path: [String]
        let reason: String
    }

    private enum KeyIssue {
        case decoding(DecodingError)
        case duplicate(FieldIssue)
    }

    private enum Scope {
        case alignment, alignments, alignmentGroup, alignmentGroups, alignmentTarget, cardinality, catalogUsage, clauses, coordinates
        case description, document, entries, entry, grammar, inventory, other, pattern, patterns, phonology, reading, readings
        case slot, slots, span, spans, spokenPosition, spokenPositions, wholeForm, wholeForms, words, writing
    }

    static func validate(in data: Data, supportedVersions: ClosedRange<Int>) throws -> Int {
        let syntaxError: DecodingError?
        do {
            // Validate the JSON without converting the version or materializing other values.
            _ = try JSONDecoder().decode(Document.self, from: data)
            syntaxError = nil
        } catch let error as DecodingError {
            syntaxError = error
        }
        let legacyEncoding = data.contains(0)
        let bytes: Data
        do {
            bytes = legacyEncoding ? try legacyUTF8Bytes(in: data) : data
        } catch {
            throw syntaxError ?? error
        }
        var cardinalityIssue: FieldIssue?
        var containers: [Container] = []
        var keyIssue: KeyIssue?
        var duplicateVersion = false
        var fieldVersion = supportedVersions.upperBound
        var malformedVersionStart: Data.Index?
        var versionToken: Result<Int, LanguageConfigurationError>?
        var stringStart: Data.Index?
        var escaped = false
        var lastString: ClosedRange<Data.Index>?
        var positionIssue: FieldIssue?
        var revisionIssue: FieldIssue?
        var spellingIssue: FieldIssue?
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
                guard let keyRange = lastString else { return }
                // A later colon cannot reuse this key candidate, even in malformed JSON.
                lastString = nil
                guard let container = containers.indices.last else { return }
                let atRoot = container == containers.startIndex && containers[container].arrayIndex == nil
                let valueStart = bytes.index(after: index)
                if syntaxError != nil {
                    // With broken syntax, trust only an actual root key adjacent to its colon.
                    if atRoot, isRootKey(keyRange, before: index, in: bytes),
                       (try? decodeKey(in: bytes[keyRange])) == "schemaVersion" {
                        duplicateVersion = malformedVersionStart != nil
                        malformedVersionStart = valueStart
                    }
                    return
                }

                let key: String
                do {
                    key = try decodeKey(in: bytes[keyRange])
                } catch let error as DecodingError {
                    if keyIssue == nil { keyIssue = .decoding(error) }
                    containers[container].member = nil
                    return
                }
                let isVersion = atRoot && key == "schemaVersion"
                if !containers[container].keys.insert(key).inserted {
                    duplicateVersion = duplicateVersion || isVersion
                    if keyIssue == nil {
                        let reason = containers[container].scope == .inventory
                            ? LanguageConfigurationError.duplicatePhoneme(id: key).message : "duplicate configuration field `\(key)`"
                        let path = containers.dropLast().compactMap { $0.arrayIndex.map(String.init) ?? $0.member } + [key]
                        keyIssue = .duplicate(FieldIssue(path: path, reason: reason))
                    }
                }
                containers[container].member = key
                if isVersion, versionToken == nil {
                    let token = schemaVersion(in: bytes, from: valueStart)
                    versionToken = token
                    if let version = try? token.get() { fieldVersion = version }
                }
                if fieldVersion >= LanguageConfiguration.grammarPersistenceVersion, revisionIssue == nil,
                   containers[container].scope == .catalogUsage, key == "builtInRevision",
                   let reason = invalidInteger(
                       in: bytes, from: bytes.index(after: index),
                       nonInteger: "built-in catalog revision must be an integer token",
                       outsideRange: "unsupported built-in catalog revision outside the integer range"
                   ) {
                    let path = containers.dropLast().compactMap { $0.arrayIndex.map(String.init) ?? $0.member } + [key]
                    revisionIssue = FieldIssue(path: path, reason: reason)
                }
                if fieldVersion >= LanguageConfiguration.wholeFormCoverageVersion, positionIssue == nil,
                   containers[container].scope == .spokenPosition, key == "wordIndex",
                   let reason = invalidInteger(
                       in: bytes, from: bytes.index(after: index),
                       nonInteger: "whole-form wordIndex must be an integer token",
                       outsideRange: "whole-form wordIndex is outside the integer range"
                   ) {
                    let path = containers.dropLast().compactMap { $0.arrayIndex.map(String.init) ?? $0.member } + [key]
                    positionIssue = FieldIssue(path: path, reason: reason)
                }
                if fieldVersion >= LanguageConfiguration.constructionPersistenceVersion, cardinalityIssue == nil,
                   containers[container].scope == .cardinality, key == "minimum" || key == "maximum",
                   let reason = invalidInteger(
                       in: bytes, from: bytes.index(after: index),
                       nonInteger: "construction cardinality must be an integer token",
                       outsideRange: "construction cardinality is outside the integer range"
                   ) {
                    let path = containers.dropLast().compactMap { $0.arrayIndex.map(String.init) ?? $0.member } + [key]
                    cardinalityIssue = FieldIssue(path: path, reason: reason)
                }
                if fieldVersion >= LanguageConfiguration.writingPersistenceVersion, spellingIssue == nil,
                   containers[container].scope == .span, key == "formIndex",
                   let reason = invalidSpellingCoordinate(in: bytes, from: bytes.index(after: index)) {
                    let path = containers.dropLast().compactMap { $0.arrayIndex.map(String.init) ?? $0.member } + [key]
                    spellingIssue = FieldIssue(path: path, reason: reason)
                }
            case UInt8(ascii: "-"), UInt8(ascii: "0")...UInt8(ascii: "9"):
                // In an integer array, inspect each number only at its first byte.
                if syntaxError == nil, fieldVersion >= LanguageConfiguration.writingPersistenceVersion, spellingIssue == nil,
                   containers.last?.scope == .coordinates,
                   [0x20, 0x09, 0x0A, 0x0D, UInt8(ascii: "["), UInt8(ascii: ",")].contains(bytes[bytes.index(before: index)]),
                   let reason = invalidSpellingCoordinate(in: bytes, from: index) {
                    let path = containers.compactMap { $0.arrayIndex.map(String.init) ?? $0.member }
                    spellingIssue = FieldIssue(path: path, reason: reason)
                }
            default:
                break
            }
        }
        if let syntaxError {
            if !duplicateVersion, let start = malformedVersionStart {
                try validateMalformedSchemaVersion(in: bytes, from: start)
            }
            throw syntaxError
        }
        guard let versionToken else {
            throw schemaVersionError("missing schemaVersion")
        }
        let parsedVersion = try? versionToken.get()
        if let parsedVersion, !supportedVersions.contains(parsedVersion), !duplicateVersion {
            throw LanguageConfigurationError.unsupportedVersion(parsedVersion)
        }
        if legacyEncoding, let parsedVersion, parsedVersion != 1, supportedVersions.contains(parsedVersion) {
            throw invalid("this configuration requires UTF-8 JSON")
        }
        switch keyIssue {
        case let .decoding(error): throw error
        case let .duplicate(issue): throw reported(issue, in: bytes)
        case nil: break
        }
        let version = try versionToken.get()
        let issues = [
            (LanguageConfiguration.grammarPersistenceVersion, revisionIssue),
            (LanguageConfiguration.wholeFormCoverageVersion, positionIssue),
            (LanguageConfiguration.constructionPersistenceVersion, cardinalityIssue),
            (LanguageConfiguration.writingPersistenceVersion, spellingIssue)
        ]
        if let issue = issues.first(where: { version >= $0.0 && $0.1 != nil })?.1 {
            throw reported(issue, in: bytes)
        }
        return version
    }

    private static func childScope(of parent: Container?, array: Bool) -> Scope {
        guard let parent else { return .document }
        switch (parent.scope, parent.member, array) {
        case (.document, "data", true): return .entries
        case (.document, "data", false), (.entries, nil, false): return .entry
        case (.entry, "description", false): return .description
        case (.entry, "phonology", false): return .phonology
        case (.description, "clauses", false): return .clauses
        case (.description, "readings", true): return .readings
        case (.description, "words", false): return .words
        case (.words, "grammar", false): return .grammar
        case (.grammar, "catalogUsage", false): return .catalogUsage
        case (.phonology, "phonemes", false): return .inventory
        case (.readings, nil, false): return .reading
        case (.reading, "wholeForms", true): return .wholeForms
        case (.wholeForms, nil, false): return .wholeForm
        case (.wholeForm, "spokenPositions", true): return .spokenPositions
        case (.spokenPositions, nil, false): return .spokenPosition
        case (.clauses, "clausePatterns", true), (.clauses, "phrasePatterns", true): return .patterns
        case (.patterns, nil, false): return .pattern
        case (.pattern, "slots", true): return .slots
        case (.slots, nil, false): return .slot
        case (.slot, "cardinality", false): return .cardinality
        case (.description, "writing", false): return .writing
        case (.writing, "alignments", true): return .alignments
        case (.alignments, nil, false): return .alignment
        case (.alignment, "groups", true): return .alignmentGroups
        case (.alignmentGroups, nil, false): return .alignmentGroup
        case (.alignmentGroup, "target", false): return .alignmentTarget
        case (.alignmentTarget, "spans", true): return .spans
        case (.spans, nil, false): return .span
        case (.alignmentGroup, "unitPositions", true), (.span, "segments", true): return .coordinates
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

    /// Check the original spelling of a required integer token before
    /// Foundation can round a fractional number or lose the path on integer overflow.
    private static func invalidInteger(
        in bytes: Data, from start: Data.Index, nonInteger: String, outsideRange: String
    ) -> String? {
        let value = bytes[start...].drop { [0x20, 0x09, 0x0A, 0x0D].contains($0) }
        let token = value.prefix {
            switch $0 {
            case UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "-"), UInt8(ascii: "+"),
                 UInt8(ascii: "."), UInt8(ascii: "e"), UInt8(ascii: "E"): return true
            default: return false
            }
        }
        if token.isEmpty { return nil } // Structural decoding handles other JSON types.
        if token.contains(where: { [UInt8(ascii: "."), UInt8(ascii: "e"), UInt8(ascii: "E")].contains($0) }) {
            return nonInteger
        }
        if Int(String(decoding: token, as: UTF8.self)) == nil {
            return outsideRange
        }
        return nil
    }

    private static func isRootKey(_ key: ClosedRange<Data.Index>, before colon: Data.Index, in bytes: Data) -> Bool {
        guard let previous = bytes[..<key.lowerBound].last(where: { !isWhitespace($0) }),
              previous == UInt8(ascii: "{") || previous == UInt8(ascii: ",") else { return false }
        return bytes[bytes.index(after: key.upperBound)..<colon].allSatisfy(isWhitespace)
    }

    private static func isWhitespace(_ byte: UInt8) -> Bool {
        byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D
    }

    private static func invalidSpellingCoordinate(in bytes: Data, from start: Data.Index) -> String? {
        invalidInteger(in: bytes, from: start, nonInteger: "spelling coordinate must be an integer token",
                       outsideRange: "spelling coordinate is outside the integer range")
    }

    /// Look up the variety only on failure. Its ID may occur after the repeated field.
    private static func languageID(in bytes: Data, at path: [String]) -> String? {
        guard path.first == "data" else { return nil }
        let index = path.dropFirst().first.flatMap(Int.init)
        if let root = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any] {
            if let entry = root["data"] as? [String: Any] { return entry["id"] as? String }
            guard let entries = root["data"] as? [[String: Any]], let index, entries.indices.contains(index) else { return nil }
            return entries[index]["id"] as? String
        }
        // Decoding only the selected entry's ID avoids materializing unrelated numbers.
        return try? JSONDecoder().decode(EntryOwner.self, from: bytes, configuration: index).id
    }

    private static func reported(_ issue: FieldIssue, in bytes: Data) -> LanguageConfigurationError {
        .invalidField(languageID: languageID(in: bytes, at: issue.path), path: issue.path, reason: issue.reason)
    }

    private static func schemaVersion(in bytes: Data, from start: Data.Index) -> Result<Int, LanguageConfigurationError> {
        let token = bytes[start...].drop(while: isWhitespace).prefix {
            !isWhitespace($0) && $0 != UInt8(ascii: ",") && $0 != UInt8(ascii: "}")
        }
        return schemaVersion(token)
    }

    private static func schemaVersion(_ token: Data) -> Result<Int, LanguageConfigurationError> {
        let digits = token.first == UInt8(ascii: "-") ? token.dropFirst() : token
        if digits.isEmpty || !digits.allSatisfy({ (0x30...0x39).contains($0) }) || (digits.first == 0x30 && digits.count > 1) {
            return .failure(schemaVersionError("schemaVersion must be an integer token"))
        }
        guard let version = Int(String(decoding: token, as: UTF8.self)) else {
            return .failure(schemaVersionError("schemaVersion is outside the integer range"))
        }
        return .success(version)
    }

    private static func schemaVersionError(_ reason: String) -> LanguageConfigurationError {
        .invalidField(languageID: nil, path: ["schemaVersion"], reason: reason)
    }

    /// Version 1 was decoded directly by JSONDecoder, which also accepts UTF-16 and UTF-32.
    /// Transcode the original text so duplicate keys and their escape sequences survive inspection.
    private static func legacyUTF8Bytes(in data: Data) throws -> Data {
        guard data.count >= 4 else { throw invalid("this configuration requires UTF-8 JSON") }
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

    private static func validateMalformedSchemaVersion(in bytes: Data, from start: Data.Index) throws {
        let field = bytes[start...].drop(while: isWhitespace).prefix { $0 != UInt8(ascii: ",") && $0 != UInt8(ascii: "}") }
        let end = field.lastIndex { !isWhitespace($0) }.map { bytes.index(after: $0) } ?? field.startIndex
        let token = field[..<end]
        // Avoid consuming another field or a nested structure to guess at a malformed scalar.
        if token.contains(where: { [UInt8(ascii: "\""), UInt8(ascii: ":"), UInt8(ascii: "["), UInt8(ascii: "]"), UInt8(ascii: "{")].contains($0) }) {
            return
        }

        let error: LanguageConfigurationError
        switch schemaVersion(token) {
        case .success: return
        case let .failure(issue): error = issue
        }
        // Attribute the syntax failure to the header only if replacing that scalar repairs the document.
        var repaired = bytes
        repaired.replaceSubrange(token.startIndex..<token.endIndex, with: [UInt8(ascii: "0")])
        if (try? JSONDecoder().decode(Document.self, from: repaired)) != nil { throw error }
    }
}
