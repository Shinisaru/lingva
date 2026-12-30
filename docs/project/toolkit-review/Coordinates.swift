import Foundation
import LingvaKit

/// Run from the package root. Pass a writable directory and optionally --require-rejection.
@main
struct Coordinates {
    private struct Field {
        let key: String
        let owner: String
        let path: String
        let value: String
    }

    private static let fields = [
        Field(key: "wordIndex", owner: "example-grammar",
              path: "description/readings/0/morphemes/2/spans/0/wordIndex", value: "1"),
        Field(key: "moraIndex", owner: "phrase-demo",
              path: "phonologicalForms/at/moraTones/1/moraIndex", value: "1"),
        Field(key: "word", owner: "phrase-demo",
              path: "phonologicalPhrases/grouped/intonation/0/anchor/word", value: "1"),
        Field(key: "index", owner: "phrase-demo",
              path: "phonologicalPhrases/grouped/intonation/1/anchor/index", value: "2"),
        Field(key: "a", owner: "phrase-demo",
              path: "phonology/moraicAnalysis/nucleusMoras/a", value: "1")
    ]

    static func main() throws {
        let files = URL(fileURLWithPath: "Tests/LingvaKitTests/Fixtures/LegacyConfiguration")
        precondition(CommandLine.arguments.count > 1, "Supply the directory for generated files")
        let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let entries = try ["grammar-v24", "phrase-v23"].flatMap { name in
            try LanguageConfiguration.load(from: files.appendingPathComponent(name + ".json")).entries
        }
        defer { try? FileManager.default.removeItem(at: folder) }
        let failures = try [entries, Array(entries.reversed())].enumerated().reduce(0) { count, item in
            let original = try LanguageConfiguration(entries: item.element).withFamilyHierarchy(families: [], legacyGroups: [])
            let url = folder.appendingPathComponent("control-\(item.offset).json")
            try original.save(to: url)
            let control = try String(contentsOf: url, encoding: .utf8)
            precondition(control.contains("\"schemaVersion\" : 33"))
            let check = try LanguageConfiguration.load(from: url)
            precondition(check.entries == item.element && check.familyHierarchy != nil)
            return try fields.reduce(count) { n, field in
                let index = item.element.firstIndex { $0.language.id == field.owner }!
                return try ["", ".000000000000000000000001", ".5"].reduce(n) { subtotal, suffix in
                    let valid = try probe(field, suffix: suffix, control: control, folder: folder, index: index)
                    return subtotal + (valid ? 0 : 1)
                }
            }
        }
        print("Failed expectations:", failures)
        if CommandLine.arguments.contains("--require-rejection") && failures != 0 { exit(1) }
    }
}

private extension Coordinates {
    private static func probe(_ field: Field, suffix: String, control: String, folder: URL, index: Int) throws -> Bool {
        let key = "\"\(field.key)\" : \(field.value)"
        let parts = control.components(separatedBy: key)
        precondition(parts.count == 2, key)
        let changed = parts.joined(separator: key + suffix)
        let sample = folder.appendingPathComponent("case.json")
        let replay = folder.appendingPathComponent("output.json")
        try Data(changed.utf8).write(to: sample)
        let label = "\(index) \(key)\(suffix)"
        do {
            let loaded = try LanguageConfiguration.load(from: sample)
            try loaded.save(to: replay)
            let restored = try String(contentsOf: replay, encoding: .utf8) == control
            print(label, "accepted, matches integer control", restored)
            return suffix.isEmpty && restored
        } catch LanguageConfigurationError.invalidField(let owner, let path, _) {
            print(label, "rejected", owner ?? "-", path.joined(separator: "/"))
            return !suffix.isEmpty && owner == field.owner &&
                path == ["data", String(index)] + field.path.components(separatedBy: "/")
        }
    }
}
