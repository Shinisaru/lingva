import Foundation
import LingvaGenerator

struct CLIResponse: Sendable {
    let status: Int32
    let stderr: Data
    let stdout: Data

    static func failure(_ error: GenerationError) -> Self {
        do {
            return Self(status: Int32(error.category.rawValue), stderr: try line(error), stdout: Data())
        } catch {
            let fallback = #"{"action":"Retry the command.","category":1,"code":"encodingFailed","operation":"command","path":[],"reason":"The diagnostic could not be encoded."}"#
            return Self(status: 1, stderr: Data((fallback + "\n").utf8), stdout: Data())
        }
    }

    static func success(_ output: CLIOutput) throws -> Self {
        Self(status: 0, stderr: Data(), stdout: try line(output))
    }

    private static func line<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(value) + Data([10])
    }
}
