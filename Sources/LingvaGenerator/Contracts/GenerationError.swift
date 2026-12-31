import Foundation

/// A recoverable failure, suitable for both Swift and command-line clients.
public struct GenerationError: Error, Codable, Equatable, Sendable {
    public enum Category: Int, Codable, Sendable {
        case failure = 1
        case input = 2
        case prerequisite = 3
        case conflict = 4
    }

    public let action: String
    public let category: Category
    public let code: String
    public let operation: String
    public let ownerID: String?
    public let path: [String]
    public let reason: String

    public init(
        _ code: String,
        category: Category = .input,
        operation: String,
        ownerID: String? = nil,
        path: [String] = [],
        reason: String,
        action: String
    ) {
        self.action = action
        self.category = category
        self.code = code
        self.operation = operation
        self.ownerID = ownerID
        self.path = path
        self.reason = reason
    }
}

public enum GenerationLimits {
    public static let archiveBytes = 17 * 1_024 * 1_024
    public static let jsonDepth = 64
    public static let labelBytes = 256
    public static let lineagesPerSource = 256
    public static let members = 1
    public static let payloadBytes = 16 * 1_024 * 1_024
    public static let sources = 32
}

extension GenerationError {
    static func invalid(_ field: String, _ reason: String) -> Self {
        Self(
            "invalidValue", operation: "validate", path: [field], reason: reason,
            action: "Correct the indicated value and retry."
        )
    }

    static func checkLabel(_ text: String, field: String) throws {
        if text.utf8.count > GenerationLimits.labelBytes || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw invalid(field, "Use a nonblank label of at most 256 UTF-8 bytes.")
        }
    }
}
