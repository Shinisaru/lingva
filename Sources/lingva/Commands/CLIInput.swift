import Foundation
import LingvaGenerator

enum CLIInput {
    static func decisions(_ data: Data) throws -> [ChangeID: Decision] {
        let choices = try GeneratorJSON.decode([Choice].self, from: data)
        return try choices.enumerated().reduce(into: [:]) { result, item in
            let path = [String(item.offset)]
            let id: ChangeID = try identifier(item.element.changeID, path: path + ["changeID"])
            if result[id] != nil {
                throw invalid("duplicateChoice", path: path + ["changeID"], reason: "Supply each change ID once.")
            }
            switch item.element.decision {
            case .accept: result[id] = .accept
            case .reject: result[id] = .reject
            case .replace(let edit):
                result[id] = .replace(try edit.value(at: path + ["decision", "replace", "edit"]))
            }
        }
    }

    static func edits(_ data: Data) throws -> [Edit] {
        try GeneratorJSON.decode([EditFields].self, from: data).enumerated().map {
            try $0.element.value(at: [String($0.offset)])
        }
    }

    static func identifier<Domain>(_ value: String, path: [String]) throws -> GenerationIdentifier<Domain> {
        do {
            return try GenerationIdentifier(rawValue: value)
        } catch let failure as GenerationError {
            throw invalid(failure.code, path: path, reason: failure.reason)
        }
    }

    static func invalid(_ code: String, path: [String], reason: String) -> GenerationError {
        GenerationError(code, operation: "command", path: path, reason: reason,
                        action: "Correct the indicated input. Run lingva --help for command syntax.")
    }

    static func seed(_ text: String) throws -> UInt64 {
        guard text.utf8.allSatisfy({ (48...57).contains($0) }), let seed = UInt64(text) else {
            throw invalid("invalidValue", path: ["seed"], reason: "Use unsigned decimal digits within UInt64 range.")
        }
        return seed
    }

    static func sources(_ data: Data) throws -> [SourceSpec] {
        let sources = try GeneratorJSON.decode([SourceFields].self, from: data)
        if sources.count > GenerationLimits.sources {
            throw invalid("sourceLimit", path: ["sources"], reason: "Supply at most \(GenerationLimits.sources) sources.")
        }
        return try sources.enumerated().map { index, fields in
            do {
                if let counts = fields.counts {
                    return try SourceSpec(name: fields.name, counts: counts)
                }
                return try SourceSpec(name: fields.name)
            } catch let failure as GenerationError {
                let field: [String]
                switch failure.path.first {
                case "breadth": field = ["counts", "automatic", "breadth"]
                case "counts": field = ["counts", "exact"]
                default: field = failure.path
                }
                throw invalid(failure.code, path: [String(index)] + field, reason: failure.reason)
            }
        }
    }
}

private extension CLIInput {
    struct Choice: Codable {
        let changeID: String
        let decision: DecisionFields
    }

    enum DecisionFields: Codable {
        case accept
        case reject
        case replace(edit: EditFields)
    }

    enum EditFields: Codable {
        case addLineage(sourceID: String, kind: LineageKind, label: String)
        case protectLineage(lineageID: String, isProtected: Bool)
        case removeLineage(lineageID: String)
        case renameLineage(lineageID: String, label: String)
        case renameSource(sourceID: String, label: String)
    }

    struct SourceFields: Codable {
        let counts: RootCounts?
        let name: String?
    }
}

private extension CLIInput.EditFields {
    func value(at path: [String]) throws -> Edit {
        switch self {
        case .addLineage(let id, let kind, let label):
            return .addLineage(to: try CLIInput.identifier(id, path: path + ["addLineage", "sourceID"]),
                               kind: kind, label: label)
        case .protectLineage(let id, let isProtected):
            return .protectLineage(try CLIInput.identifier(id, path: path + ["protectLineage", "lineageID"]), isProtected)
        case .removeLineage(let id):
            return .removeLineage(try CLIInput.identifier(id, path: path + ["removeLineage", "lineageID"]))
        case .renameLineage(let id, let label):
            return .renameLineage(try CLIInput.identifier(id, path: path + ["renameLineage", "lineageID"]), label)
        case .renameSource(let id, let label):
            return .renameSource(try CLIInput.identifier(id, path: path + ["renameSource", "sourceID"]), label)
        }
    }
}
