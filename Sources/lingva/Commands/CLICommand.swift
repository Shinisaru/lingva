import Foundation
import LingvaGenerator

enum CLICommand: Sendable {
    enum ProjectOperation: Sendable {
        case accept(ReviewToken)
        case apply(ReviewToken)
        case decide([ChangeID: Decision], ReviewToken)
        case discard(ReviewToken)
        case edit([Edit])
        case inspect
        case review(ReviewID)
        case run(StepOperation)
    }

    case create(URL, UInt64, [SourceSpec])
    case help
    case list
    case project(URL, ProjectOperation)
}

extension CLICommand {
    static func parse(_ arguments: [String], read: (URL) throws -> Data) throws -> Self {
        switch arguments {
        case [], ["help"], ["--help"], ["-h"]: return .help
        case ["list"]: return .list
        default: break
        }

        let name = arguments[0]
        let tail = arguments.dropFirst()
        do {
            switch name {
            case "create":
                let fields = try Arguments(tail, positional: ["project"], options: ["seed", "sources"])
                let seed = try CLIInput.seed(fields.required("seed"))
                let sources = try fields.options["sources"].map { path in
                    try CLIInput.sources(readInput(path, field: "sources", read: read))
                } ?? []
                return .create(try fileURL(fields.positions[0], field: "project"), seed, sources)
            case "run":
                let fields = try Arguments(tail, positional: ["step", "project"], options: ["input"])
                let step = try GenerationStep(path: fields.positions[0])
                let data = try fields.options["input"].map { try readInput($0, field: "input", read: read) }
                let operation = try StepOperation(step: step, input: data ?? Data("{}".utf8))
                return .project(try fileURL(fields.positions[1], field: "project"), .run(operation))
            case "inspect":
                return try project(tail) { _ in .inspect }
            case "review":
                return try project(tail, options: ["id"]) {
                    .review(try CLIInput.identifier($0.required("id"), path: ["id"]))
                }
            case "edit":
                return try project(tail, options: ["input"]) {
                    .edit(try CLIInput.edits(readInput($0.required("input"), field: "input", read: read)))
                }
            case "decide":
                return try project(tail, options: ["input", "token"]) {
                    let token = try CLIInput.identifier($0.required("token"), path: ["token"]) as ReviewToken
                    let choices = try CLIInput.decisions(readInput($0.required("input"), field: "input", read: read))
                    return .decide(choices, token)
                }
            case "apply", "accept", "discard":
                return try project(tail, options: ["token"]) {
                    let token = try CLIInput.identifier($0.required("token"), path: ["token"]) as ReviewToken
                    switch name {
                    case "apply": return .apply(token)
                    case "accept": return .accept(token)
                    default: return .discard(token)
                    }
                }
            case "list", "help", "--help", "-h":
                throw CLIInput.invalid("unexpectedArgument", path: [], reason: "This command takes no arguments.")
            default:
                throw CLIInput.invalid("unknownCommand", path: ["command"], reason: "Unknown command \(name).")
            }
        } catch let error as GenerationError {
            throw GenerationError(
                error.code, category: error.category, operation: name, ownerID: error.ownerID,
                path: error.path, reason: error.reason, action: error.action
            )
        }
    }

    static func readFile(_ url: URL) throws -> Data {
        let fileURL = url.resolvingSymlinksInPath()
        guard try fileURL.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw CocoaError(.fileReadUnknown)
        }
        let file = try FileHandle(forReadingFrom: fileURL)
        defer { try? file.close() }
        return try file.read(upToCount: GenerationLimits.payloadBytes + 1) ?? Data()
    }
}

private extension CLICommand {
    struct Arguments {
        let options: [String: String]
        let positions: [String]

        init(_ tail: ArraySlice<String>, positional labels: [String], options allowed: Set<String>) throws {
            let positions = Array(tail.prefix(labels.count))
            try labels.enumerated().forEach { index, label in
                if index >= positions.count || positions[index].isEmpty || positions[index].hasPrefix("--") {
                    throw CLIInput.invalid("missingArgument", path: [label], reason: "Supply \(label).")
                }
            }
            self.positions = positions
            var flags = tail.dropFirst(labels.count)
            var values: [String: String] = [:]
            while let flag = flags.popFirst() {
                let index = tail.count - flags.count - 1
                let parts = flag.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                let name = parts.first ?? ""
                let key = String(name.dropFirst(2))
                if !name.hasPrefix("--") || !allowed.contains(key) {
                    throw CLIInput.invalid("unexpectedArgument", path: ["arguments", String(index)],
                                           reason: "Unexpected argument \(flag).")
                }
                if values[key] != nil {
                    throw CLIInput.invalid("duplicateOption", path: [key], reason: "Supply \(name) only once.")
                }
                let value: String?
                if let attached = parts.dropFirst().first {
                    value = String(attached)
                } else if flags.first?.hasPrefix("--") == false {
                    value = flags.popFirst()
                } else {
                    value = nil
                }
                guard let value, !value.isEmpty else {
                    throw CLIInput.invalid("missingArgument", path: [key], reason: "Supply a value for \(name).")
                }
                values[key] = value
            }
            options = values
        }
    }

    static func fileURL(_ path: String, field: String) throws -> URL {
        if path.utf8.contains(0) {
            throw CLIInput.invalid("invalidPath", path: [field], reason: "Use a path without a NUL character.")
        }
        return URL(fileURLWithPath: path, isDirectory: false)
    }

    static func project(
        _ arguments: ArraySlice<String>, options: Set<String> = [], operation: (Arguments) throws -> ProjectOperation
    ) throws -> Self {
        let fields = try Arguments(arguments, positional: ["project"], options: options)
        return .project(try fileURL(fields.positions[0], field: "project"), try operation(fields))
    }

    static func readInput(_ path: String, field: String, read: (URL) throws -> Data) throws -> Data {
        let url = try fileURL(path, field: field)
        do {
            return try read(url)
        } catch {
            throw CLIInput.invalid("unreadableInput", path: [field], reason: "Cannot read \(path) as a regular file.")
        }
    }
}

private extension CLICommand.Arguments {
    func required(_ key: String) throws -> String {
        guard let value = options[key] else {
            throw CLIInput.invalid("missingArgument", path: [key], reason: "Supply --\(key).")
        }
        return value
    }
}
