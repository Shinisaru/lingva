import Foundation
import LingvaKit

@main
struct PerformanceBenchmark {
    static func main() throws {
        let arguments = Array(CommandLine.arguments.dropFirst())
        try require(arguments.count == 3, "usage: Performance WORKDIR SIZES SAMPLES")
        let sizes = try arguments[1].split(separator: ",", omittingEmptySubsequences: false).map { value in
            try unwrap(Int(value), "invalid size \(value)")
        }
        let samples = try unwrap(Int(arguments[2]), "invalid sample count")
        try require(!sizes.isEmpty && sizes.allSatisfy { $0 >= 3 } && samples >= 3, "sizes and sample count must be at least three")

        let directory = URL(fileURLWithPath: arguments[0], isDirectory: true)
            .appendingPathComponent("cases-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        print("entries_per_variety\tfile_bytes\toperation\tcalls_per_sample\tsamples\tmin_ms\tmedian_ms\tmax_ms\tconsumed_count\tsamples_ms")
        try sizes.forEach { try run(size: $0, samples: samples, in: directory) }
    }
}

private extension PerformanceBenchmark {
    static func measure<Result>(
        _ name: String, size: Int, bytes: Int, samples: Int, calls: Int = 1,
        operation: () throws -> Result, consume: (Result) -> Int
    ) throws {
        let clock = ContinuousClock()
        let warmup = try (0..<2).reduce(0) { count, _ in count + consume(try operation()) }
        var observed = warmup
        let timings = try (0..<samples).map { _ in
            let start = clock.now
            let result = try operation()
            let elapsed = start.duration(to: clock.now).components
            observed += consume(result)
            return (Double(elapsed.seconds) * 1_000 + Double(elapsed.attoseconds) / 1e15) / Double(calls)
        }
        let sorted = timings.sorted()
        let middle = (sorted[(samples - 1) / 2] + sorted[samples / 2]) / 2
        let format = { (value: Double) in String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), value) }
        print([String(size), String(bytes), name, String(calls), String(samples), format(sorted[0]), format(middle),
               format(sorted[samples - 1]), String(observed), timings.map(format).joined(separator: ",")].joined(separator: "\t"))
    }

    static func run(size: Int, samples: Int, in directory: URL) throws {
        let source = try PerformanceFixture.make(size: size).configuration
        let url = directory.appendingPathComponent("fixture.json")
        let resave = directory.appendingPathComponent("resave.json")
        try source.save(to: url)
        let bytes = try Data(contentsOf: url)
        let header = try JSONDecoder().decode(SchemaHeader.self, from: bytes)
        try require(header.schemaVersion == 32, "expected schema 32")
        let reopened = try LanguageConfiguration.load(from: url)
        try require(reopened.entries == source.entries, "round trip altered the authored entries")
        try reopened.save(to: resave)
        let savedAgain = try Data(contentsOf: resave)
        try require(savedAgain == bytes, "round trip changed the flat file bytes")

        let varieties = try reopened.entries.map(Variety.init)
        let views = try varieties.map { try $0.usageView() }
        let hits = [0, size / 2, size - 1].map(Query.init)
        let misses = [Query(index: size)]
        try zip(varieties, views).forEach { variety, view in
            try validate(variety, view: view, queries: hits + misses)
        }

        try measure("fixture.setup", size: size, bytes: bytes.count, samples: samples) {
            try PerformanceFixture.make(size: size)
        } consume: { $0.configuration.entries.count }
        try measure("file.save", size: size, bytes: bytes.count, samples: samples) {
            try source.save(to: url)
        } consume: { _ in 1 }
        try measure("file.load", size: size, bytes: bytes.count, samples: samples) {
            try LanguageConfiguration.load(from: url)
        } consume: { $0.entries.count }
        try measure("usage.view.build", size: size, bytes: bytes.count, samples: samples, calls: varieties.count) {
            try varieties.map { try $0.usageView() }
        } consume: { $0.count }

        try timeQueries(varieties.map { Queries($0.description) }, mode: "ordinary", hits: hits, misses: misses,
                        size: size, bytes: bytes.count, samples: samples)
        try timeQueries(views.map(Queries.init), mode: "explicit.reused", hits: hits, misses: misses,
                        size: size, bytes: bytes.count, samples: samples)
        try measure("usage.saved.check", size: size, bytes: bytes.count, samples: samples, calls: varieties.count) {
            try varieties.map { try $0.description.checkSavedUsage(in: $0.reading, language: $0.language) }
        } consume: { $0.reduce(0) { $0 + $1.count } }
    }

    static func timeQueries(
        _ dictionaries: [Queries], mode: String, hits: [Query], misses: [Query], size: Int, bytes: Int, samples: Int
    ) throws {
        try [("hit", hits), ("miss", misses)].forEach { batch, queries in
            let calls = queries.count * dictionaries.count
            let operations: [(String, (Queries, Query) -> Int)] = [
                ("entry", { $0.entry($1.entryID) == nil ? 0 : 1 }),
                ("spelling", { $0.spelling($1.text, "writing").count }),
                ("speech", { dictionary, query in
                    let result = dictionary.speech(query.speech)
                    return result.forms.count + result.readings.count + result.spellings.count
                })
            ]
            try operations.forEach { operation, lookup in
                try measure("\(mode).\(operation).\(batch)", size: size, bytes: bytes, samples: samples, calls: calls) {
                    dictionaries.reduce(0) { total, dictionary in
                        queries.reduce(total) { $0 + lookup(dictionary, $1) }
                    }
                } consume: { $0 }
            }
        }
    }

    static func validate(_ variety: Variety, view: LanguageDescription.DictionaryUsage, queries: [Query]) throws {
        let description = variety.description
        let words = try unwrap(description.words, "missing vocabulary")
        let writing = try unwrap(description.writing, "missing writing")
        let system = try unwrap(writing.systems.first { $0.id == "writing" }, "missing writing system")
        try queries.forEach { query in
            let entry = words.entries.first { $0.id == query.entryID }
            let spellings = system.spellings.filter { $0.text == query.text }
            let spoken = words.entries.flatMap { candidate in
                candidate.forms.filter { $0.phonologicalFormIDs == query.speech }.map { _ in candidate.id }
            }
            let readings = description.readings.filter { $0.phrase.forms == query.speech }.map(\.id)
            let links = variety.clauses.usageRestrictionLinks.filter { $0.entryID == query.entryID }
            let expectedUsage = try links.map { link in
                let definition = try unwrap(variety.clauses.usageRestrictions.first { $0.id == link.restrictionID }, "missing definition")
                return LanguageDescription.DictionaryUsageLink(link: link, restriction: definition)
            }
            try [Queries(description), Queries(view)].forEach { dictionary in
                let found = dictionary.entry(query.entryID)
                let written = dictionary.spelling(query.text, "writing")
                let sound = dictionary.speech(query.speech)
                try require(found?.entry == entry && (found == nil || found?.languageID == variety.language.id), "entry scan mismatch")
                try require(written.map(\.spelling) == spellings && written.allSatisfy { $0.languageID == variety.language.id },
                            "spelling scan mismatch")
                try written.forEach { match in
                    let links = writing.links.filter { $0.systemID == system.id && $0.spellingID == match.spelling.id }
                    try require(match.links.map(\.link) == links, "spelling link scan mismatch")
                }
                try require(sound.forms.map(\.entryID) == spoken && sound.readings.map(\.reading.id) == readings &&
                            sound.languageID == variety.language.id, "speech scan mismatch")
            }
            try require((view.inspectDictionaryEntry(query.entryID)?.usageLinks ?? []) == expectedUsage, "explicit links mismatch")
            try require(view.lookupDictionarySpeech(query.speech).forms.allSatisfy { $0.usageLinks == expectedUsage },
                        "spoken usage scan mismatch")
        }
        let selected = try unwrap(variety.reading.usageSelections.first, "missing usage selection")
        let definition = try unwrap(variety.clauses.usageRestrictions.first { $0.id == selected.restrictionID }, "missing selected definition")
        let word = try unwrap(variety.reading.grammarReading.words.first { $0.id == selected.wordID }?.lexicalReference,
                              "missing lexical selection")
        let links = variety.clauses.usageRestrictionLinks.filter {
            $0.entryID == word.entryID && $0.restrictionID == definition.id && ($0.formID == nil || $0.formID == word.formID)
        }
        let register = try unwrap(selected.context.register, "missing fixture register")
        let expected: UsageCheck.Outcome = definition.requirements.allSatisfy { $0.allowedValues.contains(register) } ? .fits : .conflicts
        let results = try description.checkSavedUsage(in: variety.reading, language: variety.language)
        try require(results.count == 1 && results.first?.links == links && results.first?.restriction == definition &&
                    results.first?.check.outcome == expected, "saved usage scan mismatch")
    }
}

private struct BenchmarkFailure: Error, CustomStringConvertible {
    let description: String
}

private struct Queries {
    let entry: (String) -> LanguageDescription.DictionaryEntryInspection?
    let speech: ([String]) -> LanguageDescription.DictionarySpokenLookup
    let spelling: (String, String) -> [LanguageDescription.DictionarySpellingMatch]

    init(_ description: LanguageDescription) {
        entry = description.inspectDictionaryEntry
        speech = description.lookupDictionarySpeech
        spelling = description.lookupDictionarySpelling
    }

    init(_ view: LanguageDescription.DictionaryUsage) {
        entry = view.inspectDictionaryEntry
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

private struct SchemaHeader: Decodable {
    let schemaVersion: Int
}

private struct Variety {
    let clauses: ClauseStructure
    let description: LanguageDescription
    let language: Language
    let reading: ClauseReading

    init(_ entry: LanguageConfiguration.Entry) throws {
        let description = try unwrap(entry.description, "missing variety description")
        self.clauses = try unwrap(description.clauses, "missing clause structure")
        self.description = description
        self.language = entry.language
        self.reading = try unwrap(description.clauseReadings.first, "missing interpretation")
    }
}

private extension Variety {
    func usageView() throws -> LanguageDescription.DictionaryUsage {
        try description.dictionaryWithUsageRestrictions(clauses.usageRestrictions, links: clauses.usageRestrictionLinks)
    }
}

private func require(_ condition: Bool, _ message: String) throws {
    if !condition { throw BenchmarkFailure(description: message) }
}

private func unwrap<Value>(_ value: Value?, _ message: String) throws -> Value {
    guard let value else { throw BenchmarkFailure(description: message) }
    return value
}
