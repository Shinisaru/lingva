import Foundation

/// Inspect configuration JSON for information JSONDecoder can discard during decoding.
enum ConfigurationKeyValidator {
    private struct Container {
        let minimumVersion: Int
        let scope: Scope
        var arrayIndex: Int?
        var arrayValueChecked = false
        var keys: Set<String> = []
        var member: String?
        var payloadKind: String?
        var pendingPayload: [(key: String, value: PayloadValue)] = []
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

    private enum Scope: Equatable {
        case alignment, alignments, alignmentGroup, alignmentGroups, alignmentTarget, anchor, cardinality, catalogUsage
        case clauses, coordinates, detailedSpan, detailedSpans, description, document, entries, entry, form, forms
        case grammar, intonation, intonationEvent, inventory, material, moraAnnotation, moraAnnotations, moraicAnalysis, moras, morpheme, morphemes
        case nonlocalEffect, nonlocalRule, nonlocalRules, nucleusMoras, other, pattern, patterns, payloadArray(Int), phoneException
        case phoneExceptions, phonology, phrase, phrases, phrasing, placement, prosodicHost, prosodicTier, reading, readings
        case sequenceRule, sequenceRules, slot, slots, span, spans, spokenPosition, spokenPositions, stressRule, syllableAnnotation, syllableAnnotations
        case toneAnalysis, toneBearer, toneBearers, toneDocking, toneDockings, toneOccurrence, toneOccurrences
        case wholeForm, wholeForms, words, writing, sequenceOutput, sequenceSlot, moraOrigin, moraOrigins
    }

    private struct PayloadValue {
        enum Action {
            case edit(Int)
            case issue(String)
            case malformed
        }

        let action: Action
        let path: [String]
        let range: Range<Data.Index>
        var version: Int
    }

    private struct PayloadValues {
        struct Edit {
            let range: Range<Data.Index>
            let value: Int
            let version: Int
        }

        struct Malformed {
            let path: [String]
            let range: Range<Data.Index>
        }

        var edits: [Edit] = []
        var issues: [(version: Int, field: FieldIssue)] = []
        var malformed: Malformed?
        var multipleMalformed = false

        mutating func record(_ value: PayloadValue) {
            switch value.action {
            case let .edit(integer):
                edits.append(Edit(range: value.range, value: integer, version: value.version))
            case let .issue(reason):
                if !issues.contains(where: { $0.version == value.version }) {
                    issues.append((value.version, FieldIssue(path: value.path, reason: reason)))
                }
            case .malformed:
                if malformed == nil {
                    malformed = Malformed(path: value.path, range: value.range)
                } else {
                    multipleMalformed = true
                }
            }
        }

        func normalized(_ data: Data, version: Int) -> Data {
            var result = Data()
            var next = data.startIndex
            edits.forEach { edit in
                guard edit.version <= version else { return }
                result.append(data[next..<edit.range.lowerBound])
                result.append(contentsOf: String(edit.value).utf8)
                next = edit.range.upperBound
            }
            if next == data.startIndex { return data }
            result.append(data[next...])
            return result
        }
    }

    private static let fractionReason = "expected an exact integer payload value"

    static func validate(in data: Data, supportedVersions: ClosedRange<Int>) throws -> (version: Int, bytes: Data) {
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
        var payloadValues = PayloadValues()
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
                let minimum = scope == .description ? 24 : containers.last?.minimumVersion ?? 1
                containers.append(Container(minimumVersion: minimum, scope: scope, arrayIndex: isArray ? 0 : nil))
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                if let container = containers.popLast() {
                    container.pendingPayload.forEach { pending in
                        guard let variant = taggedPayloadVersion(container.scope, kind: container.payloadKind, key: pending.key),
                              max(variant, pending.value.version) <= fieldVersion else { return }
                        var value = pending.value
                        value.version = max(variant, value.version)
                        recordPayload(value, containers: &containers, payload: &payloadValues)
                    }
                }
            case UInt8(ascii: ","):
                if let container = containers.indices.last {
                    containers[container].arrayIndex? += 1
                    containers[container].arrayValueChecked = false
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
                    // With broken syntax, trust only an object key adjacent to its colon.
                    guard containers[container].arrayIndex == nil, isObjectKey(keyRange, before: index, in: bytes),
                          let key = try? decodeKey(in: bytes[keyRange]) else { return }
                    if atRoot && key == "schemaVersion" {
                        duplicateVersion = malformedVersionStart != nil
                        malformedVersionStart = valueStart
                    }
                    containers[container].member = key
                    inspectPayloadField(key, at: valueStart, in: bytes, containers: &containers, payload: &payloadValues,
                                        fieldVersion: fieldVersion, syntaxError: true)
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
                inspectPayloadField(key, at: valueStart, in: bytes, containers: &containers, payload: &payloadValues,
                                    fieldVersion: fieldVersion, syntaxError: false)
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
            case 0x2B, 0x2D, 0x2E, 0x30...0x39, 0x49, 0x4E:
                // In an integer array, inspect each number only at its first byte.
                if let container = containers.indices.last, !containers[container].arrayValueChecked,
                   let minimum = payloadArrayVersion(containers[container].scope),
                   max(minimum, containers[container].minimumVersion) <= fieldVersion,
                   isArrayValueStart(in: bytes, at: index) {
                    containers[container].arrayValueChecked = true
                    if let value = payloadValue(in: bytes, from: index, version: max(minimum, containers[container].minimumVersion),
                                                syntaxError: syntaxError != nil,
                                                path: containers.compactMap { $0.arrayIndex.map(String.init) ?? $0.member }) {
                        recordPayload(value, containers: &containers, payload: &payloadValues)
                    }
                }
                if syntaxError == nil, fieldVersion >= LanguageConfiguration.writingPersistenceVersion, spellingIssue == nil,
                   containers.last?.scope == .coordinates, isArrayValueStart(in: bytes, at: index),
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
            if !legacyEncoding, !payloadValues.multipleMalformed, let candidate = payloadValues.malformed {
                try validateMalformedPayload(candidate, in: bytes, supportedVersions: supportedVersions)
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
        if let issue = payloadValues.issues.first(where: { $0.version <= version }) {
            throw reported(issue.field, in: bytes)
        }
        return (version, payloadValues.normalized(data, version: version))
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
        case (.entry, "phonologicalForms", false): return .forms
        case (.forms, .some, false): return .form
        case (.form, "syllableTones", true): return .syllableAnnotations
        case (.syllableAnnotations, nil, false): return .syllableAnnotation
        case (.form, "moraTones", true): return .moraAnnotations
        case (.moraAnnotations, nil, false): return .moraAnnotation
        case (.form, "phoneExceptions", true): return .phoneExceptions
        case (.phoneExceptions, nil, false): return .phoneException
        case (.phonology, "moraicAnalysis", false): return .moraicAnalysis
        case (.moraicAnalysis, "nucleusMoras", false): return .nucleusMoras
        case (.phonology, "primaryStressRule", false): return .stressRule
        case (.phonology, "sequenceRules", true): return .sequenceRules
        case (.sequenceRules, nil, false): return .sequenceRule
        case (.sequenceRule, "output", true): return .sequenceOutput
        case (.sequenceOutput, nil, false): return .sequenceSlot
        case (.sequenceSlot, "material", false): return .material
        case (.sequenceSlot, "placement", false): return .placement
        case (.sequenceSlot, "moras", false): return .moras
        case (.material, "sources", true): return .payloadArray(13)
        case (.moras, "origins", true): return .moraOrigins
        case (.moraOrigins, nil, false): return .moraOrigin
        case (.phonology, "nonlocalRules", true): return .nonlocalRules
        case (.nonlocalRules, nil, false): return .nonlocalRule
        case (.nonlocalRule, "effect", false): return .nonlocalEffect
        case (.entry, "phonologicalPhrases", false): return .phrases
        case (.phrases, .some, false), (.reading, "phrase", false): return .phrase
        case (.phrase, "intonation", true): return .intonation
        case (.intonation, nil, false): return .intonationEvent
        case (.intonationEvent, "anchor", false): return .anchor
        case (.phrase, "phrasing", true): return .phrasing
        case (.phrasing, nil, false): return .prosodicTier
        case (.prosodicTier, "breaks", true): return .payloadArray(19)
        case (.phrase, "toneAnalysis", false): return .toneAnalysis
        case (.toneAnalysis, "occurrences", true): return .toneOccurrences
        case (.toneOccurrences, nil, false): return .toneOccurrence
        case (.toneOccurrence, "bearers", true), (.toneAnalysis, "tonelessBearers", true): return .toneBearers
        case (.toneBearers, nil, false): return .toneBearer
        case (.toneAnalysis, "dockings", true): return .toneDockings
        case (.toneDockings, nil, false): return .toneDocking
        case (.reading, "morphemes", true): return .morphemes
        case (.morphemes, nil, false): return .morpheme
        case (.morpheme, "prosodicHost", false): return .prosodicHost
        case (.morpheme, "spans", true): return .detailedSpans
        case (.detailedSpans, nil, false): return .detailedSpan
        case (.detailedSpan, "segments", true): return .payloadArray(24)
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

    private static func hasTaggedPayload(_ scope: Scope) -> Bool {
        switch scope {
        case .anchor, .stressRule, .material, .placement, .moras, .moraOrigin, .toneBearer, .nonlocalEffect: true
        default: false
        }
    }

    private static func inspectPayloadField(
        _ key: String, at start: Data.Index, in bytes: Data, containers: inout [Container], payload: inout PayloadValues,
        fieldVersion: Int, syntaxError: Bool
    ) {
        let index = containers.count - 1
        let scope = containers[index].scope
        if key == "kind" && hasTaggedPayload(scope) {
            containers[index].payloadKind = quotedValue(in: bytes, from: start)
        }
        guard let version = payloadFieldVersion(scope, key: key) else { return }
        let minimum = max(version, containers[index].minimumVersion)
        if minimum <= fieldVersion,
           let value = payloadValue(in: bytes, from: start, version: minimum, syntaxError: syntaxError,
                                    path: containers.dropLast().compactMap { $0.arrayIndex.map(String.init) ?? $0.member } + [key]) {
            recordPayload(value, containers: &containers, payload: &payload)
        }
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

    private static func isArrayValueStart(in bytes: Data, at index: Data.Index) -> Bool {
        guard index > bytes.startIndex else { return false }
        let previous = bytes[bytes.index(before: index)]
        return isWhitespace(previous) || previous == 0x5B || previous == 0x2C
    }

    private static func isObjectKey(_ key: ClosedRange<Data.Index>, before colon: Data.Index, in bytes: Data) -> Bool {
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

    private static func malformedPayloadToken(in bytes: Data, from start: Data.Index) -> Data? {
        let remaining = bytes[start...].drop(while: isWhitespace)
        let field = remaining.prefix { ![0x22, 0x2C, 0x3A, 0x5B, 0x5D, 0x7B, 0x7D].contains($0) }
        // Only repair scalars that end at a field or array delimiter.
        if field.endIndex < remaining.endIndex, ![0x2C, 0x5D, 0x7D].contains(remaining[field.endIndex]) { return nil }
        let end = field.lastIndex { !isWhitespace($0) }.map { bytes.index(after: $0) } ?? field.startIndex
        let token = field[..<end]
        switch ConfigurationPayloadInteger.parse(token) {
        case .malformed: return token
        case .other:
            let text = String(decoding: token, as: UTF8.self)
            return ["NaN", "Infinity"].contains(text) ? token : nil
        default: return nil
        }
    }

    private static func payloadArrayVersion(_ scope: Scope) -> Int? {
        switch scope {
        case let .payloadArray(version): return version
        default: return nil
        }
    }

    private static func payloadFieldVersion(_ scope: Scope, key: String) -> Int? {
        switch (scope, key) {
        case (.syllableAnnotation, "syllableIndex"): return 6
        case (.moraAnnotation, "syllableIndex"), (.moraAnnotation, "moraIndex"), (.nucleusMoras, _): return 8
        case (.material, "segment"), (.placement, "segment"), (.placement, "group"), (.moras, "segment"),
             (.moraOrigin, "segment"), (.moraOrigin, "mora"): return 13
        case (.phoneException, "inputIndex"): return 14
        case (.anchor, "index"), (.anchor, "word"), (.anchor, "syllable"): return 15
        case (.stressRule, "offset"), (.stressRule, "window"), (.stressRule, "fallbackOffset"): return 18
        case (.toneBearer, "word"), (.toneBearer, "syllable"), (.toneBearer, "mora"), (.toneDocking, "word"): return 21
        case (.nonlocalRule, "minimumIntervening"), (.nonlocalRule, "maximumIntervening"), (.nonlocalEffect, "weight"): return 22
        case (.detailedSpan, "wordIndex"), (.prosodicHost, "wordIndex"): return 24
        default: return nil
        }
    }

    private static func payloadToken(in bytes: Data, from start: Data.Index) -> Data {
        let value = bytes[start...].drop(while: isWhitespace)
        guard let first = value.first, ConfigurationPayloadInteger.startsNumber(first) else { return value.prefix(1) }
        return value.prefix { !isWhitespace($0) && $0 != 0x2C && $0 != 0x7D && $0 != 0x5D }
    }

    private static func payloadValue(
        in bytes: Data, from start: Data.Index, version: Int, syntaxError: Bool, path: @autoclosure () -> [String]
    ) -> PayloadValue? {
        let action: PayloadValue.Action
        let token: Data
        if syntaxError {
            guard let malformed = malformedPayloadToken(in: bytes, from: start) else { return nil }
            token = malformed
            action = .malformed
        } else {
            token = payloadToken(in: bytes, from: start)
            switch ConfigurationPayloadInteger.parse(token) {
            case .integer, .other: return nil
            case let .normalized(value): action = .edit(value)
            case .fraction: action = .issue(fractionReason)
            case .overflow: action = .issue("integer payload value is outside the Int range")
            case .malformed: action = .issue("malformed integer payload value")
            }
        }
        return PayloadValue(action: action, path: path(), range: token.startIndex..<token.endIndex, version: version)
    }

    private static func quotedValue(in bytes: Data, from start: Data.Index) -> String? {
        let value = bytes[start...].drop(while: isWhitespace)
        guard value.first == 0x22 else { return nil }
        var escaped = false
        let end = value.dropFirst().firstIndex { byte in
            if escaped {
                escaped = false
                return false
            }
            escaped = byte == 0x5C
            return byte == 0x22
        }
        return end.flatMap { try? decodeKey(in: bytes[value.startIndex...$0]) }
    }

    private static func recordPayload(_ value: PayloadValue, containers: inout [Container], payload: inout PayloadValues) {
        // The discriminator may follow its payload. Wait for the enclosing variant
        // to close before treating the field as a numeric slot.
        if let index = containers.lastIndex(where: { hasTaggedPayload($0.scope) }), let key = containers[index].member {
            containers[index].pendingPayload.append((key, value))
        } else {
            payload.record(value)
        }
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

    private static func taggedPayloadVersion(_ scope: Scope, kind: String?, key: String) -> Int? {
        switch (scope, kind, key) {
        case (.material, "input", "segment"), (.material, "phone", "sources"), (.placement, "input", "segment"),
             (.placement, "inSyllable", "segment"), (.placement, "newSyllable", "group"), (.moras, "inherit", "segment"),
             (.moras, "specified", "origins"), (.moraOrigin, "input", "segment"), (.moraOrigin, "input", "mora"): return 13
        case (.anchor, "boundary", "index"), (.anchor, "syllable", "word"), (.anchor, "syllable", "syllable"): return 15
        case (.stressRule, "fixed", "offset"), (.stressRule, "weightSensitive", "window"),
             (.stressRule, "weightSensitive", "fallbackOffset"): return 18
        case (.anchor, "prosodicEdge", "index"): return 19
        case (.toneBearer, "syllable", "word"), (.toneBearer, "syllable", "syllable"), (.toneBearer, "mora", "word"),
             (.toneBearer, "mora", "syllable"), (.toneBearer, "mora", "mora"): return 21
        case (.nonlocalEffect, "penalty", "weight"): return 22
        default: return nil
        }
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

    private static func validateMalformedPayload(
        _ candidate: PayloadValues.Malformed, in bytes: Data, supportedVersions: ClosedRange<Int>
    ) throws {
        // A single repair may identify the field, while the normal scan checks its scope
        // and preserves the header and duplicate diagnostics on the repaired document.
        var repaired = bytes
        repaired.replaceSubrange(candidate.range, with: [0x30, 0x2E, 0x35])
        guard (try? JSONDecoder().decode(Document.self, from: repaired)) != nil else { return }
        do {
            _ = try validate(in: repaired, supportedVersions: supportedVersions)
        } catch LanguageConfigurationError.invalidField(let owner, let path, let reason)
            where path == candidate.path && reason == fractionReason {
            throw LanguageConfigurationError.invalidField(languageID: owner, path: path, reason: "malformed integer payload value")
        }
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
