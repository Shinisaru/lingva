import Foundation

/// JSON for the generator's discrete fields. Validate the original spelling of
/// integers and keys before a decoder can round a value or discard a duplicate.
package enum GeneratorJSON {
    package static func decode<T: Codable>(_ type: T.Type, from data: Data) throws -> T {
        var document = try JSONDocument(data, allowsNull: false)
        try document.read()
        do {
            let value = try JSONDecoder().decode(type, from: data)
            // Generator records use named fields and ordered arrays. Defaults
            // may add keys on encoding, but no supplied key may disappear.
            let expected = try JSONSerialization.jsonObject(with: JSONEncoder().encode(value), options: .fragmentsAllowed)
            let supplied = try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
            try checkFields(supplied, against: expected, path: [])
            return value
        } catch let failure as GenerationError {
            throw failure
        } catch let failure as DecodingError {
            throw decodingFailure(failure)
        } catch {
            throw invalid("invalidJSON", path: [], reason: "The record cannot be represented in generator JSON.")
        }
    }

    package static func validate(_ data: Data) throws {
        var document = try JSONDocument(data, allowsNull: true)
        try document.read()
    }
}

private struct JSONDocument {
    private let allowsNull: Bool
    private let bytes: [UInt8]
    private var index = 0
    private var path: [String] = []

    init(_ data: Data, allowsNull: Bool) throws {
        if data.count > GenerationLimits.payloadBytes {
            throw GeneratorJSON.invalid("payloadLimit", path: [], reason: "The JSON payload exceeds the size limit.")
        }
        if String(data: data, encoding: .utf8) == nil {
            throw GeneratorJSON.invalid("invalidUTF8", path: [], reason: "Expected valid UTF-8.")
        }
        self.allowsNull = allowsNull
        bytes = Array(data)
    }

    mutating func read() throws {
        try value()
        skipWhitespace()
        if index != bytes.count { throw invalid() }
    }

    private var current: UInt8? {
        index < bytes.count ? bytes[index] : nil
    }

    private mutating func array() throws {
        skipWhitespace()
        if take(93) { return }
        var position = 0
        repeat {
            path.append(String(position))
            try value()
            path.removeLast()
            position += 1
            skipWhitespace()
        } while take(44)
        if !take(93) { throw invalid() }
    }

    private mutating func integer() throws {
        let start = index
        let negative = take(45)
        if !take(48) {
            guard let byte = current, (49...57).contains(byte) else { throw invalid() }
            while let byte = current, (48...57).contains(byte) { index += 1 }
        }
        let text = String(decoding: bytes[start..<index], as: UTF8.self)
        let overflow = negative ? Int64(text) == nil : UInt64(text) == nil
        if overflow || current == 46 || current == 69 || current == 101 {
            throw GeneratorJSON.invalid("invalidInteger", path: path, reason: "Use a 64-bit integer without a fraction or exponent.")
        }
    }

    private func invalid() -> GenerationError {
        GeneratorJSON.invalid("invalidJSON", path: path, reason: "Malformed JSON at byte \(index).")
    }

    private mutating func literal(_ text: String) throws {
        if !bytes[index...].starts(with: text.utf8) { throw invalid() }
        index += text.utf8.count
    }

    private mutating func object() throws {
        skipWhitespace()
        if take(125) { return }
        var keys: Set<String> = []
        repeat {
            skipWhitespace()
            let key = try string()
            path.append(key)
            if !keys.insert(key).inserted {
                throw GeneratorJSON.invalid("duplicateKey", path: path, reason: "The same field occurs more than once.")
            }
            skipWhitespace()
            if !take(58) { throw invalid() }
            try value()
            path.removeLast()
            skipWhitespace()
        } while take(44)
        if !take(125) { throw invalid() }
    }

    private mutating func skipWhitespace() {
        while let byte = current, byte == 32 || byte == 9 || byte == 10 || byte == 13 { index += 1 }
    }

    private mutating func string() throws -> String {
        let start = index
        if !take(34) { throw invalid() }
        var escaped = false
        while let byte = current {
            if byte < 32 { throw invalid() }
            index += 1
            if byte == 34 {
                if !escaped { return String(decoding: bytes[(start + 1)..<(index - 1)], as: UTF8.self) }
                do {
                    return try JSONDecoder().decode(String.self, from: Data(bytes[start..<index]))
                } catch {
                    throw invalid()
                }
            }
            if byte == 92 {
                if current == nil { throw invalid() }
                escaped = true
                index += 1
            }
        }
        throw invalid()
    }

    private mutating func take(_ byte: UInt8) -> Bool {
        if current != byte { return false }
        index += 1
        return true
    }

    private mutating func value() throws {
        skipWhitespace()
        guard let byte = current else { throw invalid() }
        if path.count >= GenerationLimits.jsonDepth && (byte == 123 || byte == 91) {
            throw GeneratorJSON.invalid("depthLimit", path: path, reason: "JSON nesting exceeds the supported depth.")
        }
        switch byte {
        case 123:
            index += 1
            try object()
        case 91:
            index += 1
            try array()
        case 34: _ = try string()
        case 45, 48...57: try integer()
        case 116: try literal("true")
        case 102: try literal("false")
        case 110:
            try literal("null")
            if !allowsNull {
                throw GeneratorJSON.invalid("nullValue", path: path, reason: "Omit an absent field instead of using null.")
            }
        default: throw invalid()
        }
    }
}

private extension GeneratorJSON {
    static func checkFields(_ supplied: Any, against expected: Any, path: [String]) throws {
        switch supplied {
        case let fields as [String: Any]:
            let keys = expected as? [String: Any]
            try fields.sorted(by: { $0.key < $1.key }).forEach { key, item in
                guard let child = keys?[key] else {
                    throw invalid("unknownKey", path: path + [key], reason: "This field is not recognized.")
                }
                try checkFields(item, against: child, path: path + [key])
            }
        case let elements as [Any]:
            guard let values = expected as? [Any], values.count == elements.count else {
                throw invalid("invalidArray", path: path, reason: "The array does not preserve every element.")
            }
            try elements.enumerated().forEach { index, item in
                try checkFields(item, against: values[index], path: path + [String(index)])
            }
        default:
            break
        }
    }

    static func decodingFailure(_ failure: DecodingError) -> GenerationError {
        let context: DecodingError.Context
        var suffix: [String] = []
        switch failure {
        case .keyNotFound(let key, let issue):
            context = issue
            suffix = [key.stringValue]
        case .dataCorrupted(let issue), .typeMismatch(_, let issue), .valueNotFound(_, let issue):
            context = issue
        @unknown default:
            return invalid("invalidJSON", path: [], reason: "The supplied value does not match the expected input.")
        }
        let path = context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }
        return invalid("invalidJSON", path: path + suffix, reason: context.debugDescription)
    }
}

fileprivate extension GeneratorJSON {
    static func invalid(_ code: String, path: [String], reason: String) -> GenerationError {
        GenerationError(code, operation: "decode", path: path, reason: reason, action: "Correct the indicated input and retry.")
    }
}
