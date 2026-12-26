import Foundation

public struct Phone: Codable, Hashable, Identifiable, Sendable {
    public enum ValidationError: LocalizedError, Equatable {
        case emptyTranscription
        case transcriptionDelimiter
        case whitespace
    }

    public let id: String

    /// Use `init(validating:)` for authored input.
    /// - Precondition: The transcription is nonempty and contains no whitespace, square brackets or slashes.
    public init(_ id: String) {
        do {
            try self.init(validating: id)
        } catch {
            preconditionFailure(error.localizedDescription)
        }
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let transcription = try fields.decode(String.self, forKey: .id)
        do {
            try self.init(validating: transcription)
        } catch {
            throw DecodingError.dataCorruptedError(forKey: .id, in: fields, debugDescription: error.localizedDescription)
        }
    }

    public init(validating id: String) throws {
        if id.isEmpty { throw ValidationError.emptyTranscription }
        if id.unicodeScalars.contains(where: { "[]/".unicodeScalars.contains($0) }) {
            throw ValidationError.transcriptionDelimiter
        }
        if id.unicodeScalars.contains(where: { $0.properties.isWhitespace }) { throw ValidationError.whitespace }
        self.id = id
    }
}

public extension Phone.ValidationError {
    var errorDescription: String? {
        switch self {
        case .emptyTranscription: "a phone transcription must contain a sound symbol"
        case .transcriptionDelimiter: "write the phone transcription without brackets or slashes"
        case .whitespace: "a phone transcription cannot contain whitespace"
        }
    }
}
