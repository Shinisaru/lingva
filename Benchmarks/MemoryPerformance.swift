import Darwin
import Foundation
import LingvaKit

@main
struct MemoryPerformance {
    static func main() throws {
        let options = try Options(Array(CommandLine.arguments.dropFirst()))
        switch options.phase {
        case "construct":
            let configuration = try measure("fixture.construct") {
                try MemoryFixture.make(entries: options.entries, readings: options.readings, selections: options.selections)
            }
            try withExtendedLifetime(configuration) {
                try measure("file.save") { try configuration.save(to: options.file) }
            }
        case "operate":
            try operate(options)
        default:
            throw BenchmarkError(message: "unknown phase \(options.phase)")
        }
    }
}

private extension MemoryPerformance {
    static func checkRoundTrip(_ configuration: LanguageConfiguration, in file: URL) throws {
        let original = try Data(contentsOf: file)
        let header = try JSONDecoder().decode(Header.self, from: original)
        try require(header.schemaVersion == 33, "expected schema 33")
        let resave = file.deletingLastPathComponent().appendingPathComponent("resave-" + UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: resave) }
        try configuration.save(to: resave)
        let resaved = try Data(contentsOf: resave)
        try require(resaved == original, "v33 bytes changed on re-save")
    }

    @discardableResult
    static func measure<Result>(
        _ operation: String, calls: Int = 1, consume: (Result) -> Int = { _ in 1 },
        _ execute: () throws -> Result
    ) throws -> Result {
        let before = try MemorySample()
        let clock = ContinuousClock()
        let start = clock.now
        let result = try execute()
        let elapsed = start.duration(to: clock.now).components
        let after = try withExtendedLifetime(result) { try MemorySample() }
        let milliseconds = (Double(elapsed.seconds) * 1_000 + Double(elapsed.attoseconds) / 1e15) / Double(calls)
        let time = String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), milliseconds)
        print([operation, String(calls), time, String(before.resident), String(after.resident),
               String(before.peak), String(after.peak), String(consume(result))].joined(separator: "\t"))
        return result
    }

    static func operate(_ options: Options) throws {
        let configuration = try measure("file.load") { try LanguageConfiguration.load(from: options.file) }
        try require(configuration.entries.count == 2 && configuration.familyHierarchy != nil, "missing fixture owner or hierarchy")
        let varieties = try configuration.entries.map(Variety.init)
        try require(varieties.allSatisfy {
            $0.description.words?.entries.count == options.entries && $0.description.clauseReadings.count == options.readings
                && $0.description.clauseReadings.allSatisfy { $0.usageSelections.count == options.selections }
        }, "loaded fixture dimensions differ from input")
        let lexicalKeys = (positions(options.entries) + [options.entries]).map(Query.init)
        let readingKeys = (positions(options.readings) + [options.readings]).map { "reading-\($0)" }
        let samples = varieties.map { variety in positions(options.readings).map { variety.description.clauseReadings[$0] } }
        try timeQueries(varieties.map { Queries($0.description) }, lexicalKeys: lexicalKeys, readingKeys: readingKeys,
                        mode: "ordinary", repeats: options.repeats)
        try measure("usage.saved.check", calls: options.repeats * varieties.count * samples[0].count, consume: { $0 }) {
            try (0..<options.repeats).reduce(0) { count, _ in
                try zip(varieties, samples).reduce(count) { count, pair in
                    try pair.1.reduce(count) { count, interpretation in
                        try count + pair.0.description.checkSavedUsage(in: interpretation, language: pair.0.language).count
                    }
                }
            }
        }
        let views = try measure("usage.view.build", calls: varieties.count, consume: { $0.count }) {
            try varieties.map { try $0.usageView() }
        }
        try timeQueries(views.map(Queries.init), lexicalKeys: lexicalKeys, readingKeys: readingKeys,
                        mode: "explicit.reused", repeats: options.repeats)
        try withExtendedLifetime((configuration, views)) {
            if options.validate {
                try checkRoundTrip(configuration, in: options.file)
                try zip(varieties, views).forEach { try validate($0, view: $1, keys: lexicalKeys, readingKeys: readingKeys) }
            }
        }
    }

    static func positions(_ count: Int) -> [Int] {
        [0, count / 2, count - 1]
    }

    static func timeQueries(
        _ dictionaries: [Queries], lexicalKeys: [Query], readingKeys: [String], mode: String, repeats: Int
    ) throws {
        try timeQueries(dictionaries, keys: lexicalKeys, mode: mode, repeats: repeats, operations: [
            ("entry", { $0.entry($1.entryID) == nil ? 0 : 1 }),
            ("spelling", { $0.spelling($1.text, "writing").count }),
            ("speech", { dictionary, query in
                let result = dictionary.speech(query.speech)
                return result.forms.count + result.readings.count + result.spellings.count
            })
        ])
        try timeQueries(dictionaries, keys: readingKeys, mode: mode, repeats: repeats, operations: [
            ("reading", { $0.reading($1) == nil ? 0 : 1 })
        ])
    }

    static func timeQueries<Key>(
        _ dictionaries: [Queries], keys: [Key], mode: String, repeats: Int, operations: [(String, (Queries, Key) -> Int)]
    ) throws {
        let calls = repeats * dictionaries.count * keys.count
        try operations.forEach { operation, lookup in
            try measure("\(mode).\(operation)", calls: calls, consume: { $0 }) {
                (0..<repeats).reduce(0) { count, _ in
                    dictionaries.reduce(count) { count, dictionary in
                        keys.reduce(count) { $0 + lookup(dictionary, $1) }
                    }
                }
            }
        }
    }

    static func validate(
        _ variety: Variety, view: LanguageDescription.DictionaryUsage, keys: [Query], readingKeys: [String]
    ) throws {
        let description = variety.description
        let entries = try unwrap(description.words, "missing vocabulary").entries
        let writing = try unwrap(description.writing, "missing writing")
        let spellings = try unwrap(writing.systems.first { $0.id == "writing" }, "missing writing system").spellings
        let dictionaries = [Queries(description), Queries(view)]
        try keys.forEach { key in
            let entry = entries.first { $0.id == key.entryID }
            let written = spellings.filter { $0.text == key.text }
            let spoken = entries.filter { $0.forms.contains { $0.phonologicalFormIDs == key.speech } }.map(\.id)
            let readings = description.readings.filter { $0.phrase.forms == key.speech }
            try dictionaries.forEach { queries in
                try require(queries.entry(key.entryID)?.entry == entry, "entry scan mismatch")
                try require(queries.spelling(key.text, "writing").map(\.spelling) == written, "spelling scan mismatch")
                let sound = queries.speech(key.speech)
                try require(sound.forms.map(\.entryID) == spoken && sound.readings.map(\.reading) == readings, "speech scan mismatch")
            }
        }
        try readingKeys.forEach { id in
            let expected = description.readings.first { $0.id == id }
            try dictionaries.forEach { try require($0.reading(id)?.reading == expected, "reading scan mismatch") }
        }
        try positions(description.clauseReadings.count).forEach { index in
            let interpretation = description.clauseReadings[index]
            let results = try description.checkSavedUsage(in: interpretation, language: variety.language)
            try require(results.count == interpretation.usageSelections.count, "missing selected check")
            try zip(results, interpretation.usageSelections).forEach { check, selection in
                let definition = try unwrap(variety.clauses.usageRestrictions.first { $0.id == selection.restrictionID }, "missing rule")
                let reference = try unwrap(interpretation.grammarReading.words.first { $0.id == selection.wordID }?.lexicalReference,
                                           "missing lexical reference")
                let links = variety.clauses.usageRestrictionLinks.filter {
                    $0.restrictionID == definition.id && $0.entryID == reference.entryID && ($0.formID == nil || $0.formID == reference.formID)
                }
                let register = try unwrap(selection.context.register, "missing register")
                let outcome: UsageCheck.Outcome = definition.requirements.allSatisfy { $0.allowedValues.contains(register) }
                    ? .fits : .conflicts
                try require(check.restriction == definition && check.links == links && check.check.outcome == outcome,
                            "usage scan mismatch")
            }
        }
    }
}

private struct BenchmarkError: Error, CustomStringConvertible {
    let message: String

    var description: String { message }
}

private struct Header: Decodable {
    let schemaVersion: Int
}

private struct MemorySample {
    let peak: Int64
    let resident: UInt64

    init() throws {
        var usage = rusage()
        try require(getrusage(RUSAGE_SELF, &usage) == 0, "getrusage failed")
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        try require(result == KERN_SUCCESS, "task_info failed")
        self.peak = Int64(usage.ru_maxrss)
        self.resident = info.resident_size
    }
}

private struct Options {
    let entries: Int
    let file: URL
    let phase: String
    let readings: Int
    let repeats: Int
    let selections: Int
    let validate: Bool

    init(_ arguments: [String]) throws {
        try require(arguments.count == 7, "usage: MemoryPerformance PHASE FILE ENTRIES READINGS SELECTIONS REPEATS validate|sample")
        self.entries = try unwrap(Int(arguments[2]), "invalid entry count")
        self.file = URL(fileURLWithPath: arguments[1])
        self.phase = arguments[0]
        self.readings = try unwrap(Int(arguments[3]), "invalid reading count")
        self.repeats = try unwrap(Int(arguments[5]), "invalid repeat count")
        self.selections = try unwrap(Int(arguments[4]), "invalid selection count")
        self.validate = arguments[6] == "validate"
        try require(entries >= 3 && readings >= 3 && repeats > 0 && (1...4).contains(selections), "invalid workload dimensions")
    }
}

private struct Queries {
    let entry: (String) -> LanguageDescription.DictionaryEntryInspection?
    let reading: (String) -> LanguageDescription.DictionaryReadingMatch?
    let speech: ([String]) -> LanguageDescription.DictionarySpokenLookup
    let spelling: (String, String) -> [LanguageDescription.DictionarySpellingMatch]

    init(_ description: LanguageDescription) {
        entry = description.inspectDictionaryEntry
        reading = description.inspectDictionaryReading
        speech = description.lookupDictionarySpeech
        spelling = description.lookupDictionarySpelling
    }

    init(_ view: LanguageDescription.DictionaryUsage) {
        entry = view.inspectDictionaryEntry
        reading = view.inspectDictionaryReading
        speech = view.lookupDictionarySpeech
        spelling = view.lookupDictionarySpelling
    }
}

private struct Query {
    let entryID: String
    let speech: [String]
    let text: String

    init(index: Int) {
        entryID = "entry-\(index)"
        speech = ["speech-\(index)"]
        text = "text-\(index)"
    }
}

private struct Variety {
    let clauses: ClauseStructure
    let description: LanguageDescription
    let language: Language

    init(_ entry: LanguageConfiguration.Entry) throws {
        let description = try unwrap(entry.description, "missing variety description")
        self.clauses = try unwrap(description.clauses, "missing clauses")
        self.description = description
        self.language = entry.language
    }
}

private extension Variety {
    func usageView() throws -> LanguageDescription.DictionaryUsage {
        try description.dictionaryWithUsageRestrictions(clauses.usageRestrictions, links: clauses.usageRestrictionLinks)
    }
}

private func require(_ condition: Bool, _ message: String) throws {
    if !condition { throw BenchmarkError(message: message) }
}

private func unwrap<Value>(_ value: Value?, _ message: String) throws -> Value {
    guard let value else { throw BenchmarkError(message: message) }
    return value
}
