import Darwin
import Foundation
import LingvaKit

@main
struct ReloadProfile {
    static func main() throws {
        var arguments = Array(CommandLine.arguments.dropFirst())
        try require(arguments.count >= 2, "usage: ReloadProfile PHASE FILE [ENTRIES READINGS]")
        let phase = arguments.removeFirst()
        let url = URL(fileURLWithPath: arguments.removeFirst())
        switch phase {
        case "load":
            try require(arguments.isEmpty, "load takes only a file")
            try load(url)
        case "profile":
            try require(arguments.isEmpty, "profile takes only a file")
            try (0..<8).forEach { _ in
                let result = try LanguageConfiguration.load(from: url)
                try require(result.entries.count == 2, "profile result")
            }
        case "project":
            try require(arguments.isEmpty, "project takes only a file")
            try project(url)
        case "make", "check":
            try require(arguments.count == 2, "expected entry and reading counts")
            let entries = try unwrap(Int(arguments[0]), "invalid entry count")
            let readings = try unwrap(Int(arguments[1]), "invalid reading count")
            try require((1...2_048).contains(entries) && (1...2_048).contains(readings), "counts must be in 1...2048")
            if phase == "make" {
                try MemoryFixture.make(entries: entries, readings: readings, selections: 4).save(to: url)
            } else {
                try check(url, entries: entries, readings: readings)
            }
        default:
            throw ProfileFailure(message: "unknown phase \(phase)")
        }
    }
}

private extension ReloadProfile {
    static func check(_ url: URL, entries: Int, readings: Int) throws {
        let bytes = try Data(contentsOf: url)
        let header = try JSONDecoder().decode(SchemaHeader.self, from: bytes)
        try require(header.schemaVersion == 33, "expected a v33 family fixture")
        let reopened = try LanguageConfiguration.load(from: url)
        let source = try MemoryFixture.make(entries: entries, readings: readings, selections: 4)
        let hierarchy = try unwrap(reopened.familyHierarchy, "missing family hierarchy")
        try require(reopened.entries == source.entries && hierarchy.families == source.familyHierarchy?.families &&
                    hierarchy.legacyGroups == source.familyHierarchy?.legacyGroups, "authored records differ")
        try require(hierarchy.ancestors(of: "siblings")?.map(\.id) == ["root"] &&
                    hierarchy.directMembers(of: "siblings")?.map(\.language.id) == ["memory-a", "memory-b"], "family ownership")
        let resave = url.appendingPathExtension("resave")
        defer { try? FileManager.default.removeItem(at: resave) }
        try reopened.save(to: resave)
        let saved = try Data(contentsOf: resave)
        try require(saved == bytes, "round-trip bytes differ")
        try reopened.entries.forEach { entry in
            try checkQueries(entry, entries: entries, readings: readings)
        }
        print("verified \(bytes.count) v33 bytes, two distinct owners with reused IDs, and scans over \(entries) entries and \(readings) readings per variety")
    }

    static func checkQueries(_ entry: LanguageConfiguration.Entry, entries: Int, readings: Int) throws {
        let description = try unwrap(entry.description, "missing description")
        let clauses = try unwrap(description.clauses, "missing usage declarations")
        try require(clauses.words.entries.count == entries && description.readings.count == readings, "unexpected size")
        let absent = try description.dictionaryWithUsageRestrictions([], links: [])
        let matchingReadingIndices = Set([0, readings / 2, readings - 1]).sorted()
        let vocabularyIndices = Set([0, entries / 2, entries - 1] + matchingReadingIndices.map { $0 % entries }).sorted()
        try vocabularyIndices.forEach { index in
            let entryID = "entry-\(index)"
            let sound = "speech-\(index)"
            let direct = clauses.usageRestrictionLinks.filter { $0.entryID == entryID }
            let lookup = try unwrap(description.inspectDictionaryEntry(entryID), "missing entry match")
            let declared = description.readings.filter { $0.words.first?.lexicalReference?.entryID == entryID }
            let sounding = description.readings.filter { $0.phrase.forms == [sound] }
            let speech = description.lookupDictionarySpeech([sound])
            let spelling = description.lookupDictionarySpelling("text-\(index)", in: "writing")
            try require(direct.count == 8 && lookup.usageLinks.map(\.link) == direct, "entry link order or count")
            try require(lookup.usageLinks.allSatisfy { $0.restriction.languageID == entry.language.id }, "foreign rule")
            try require(lookup.entry.senses.first?.gloss == "\(entry.language.id) sense \(index)", "foreign sense")
            try require(lookup.uses.map(\.readingID) == declared.map(\.id), "entry reading scan")
            try require(speech.forms.map(\.entryID) == [entryID] && speech.forms.first?.usageLinks == lookup.usageLinks, "form evidence")
            try require(speech.readings.map(\.reading) == sounding && speech.spellings == spelling, "speech or spelling scan")
            try require(spelling.count == 1 && spelling[0].links.map(\.link.id) == ["link-\(index)"], "spelling ownership")
            try require(spelling[0].links[0].reading?.reading.id == (index == 0 ? "reading-0" : nil), "spelling reading selection")
            try require(absent.inspectDictionaryEntry(entryID)?.usageLinks == [], "explicit view leaked")
        }
        try matchingReadingIndices.forEach { index in
            let interpretation = description.clauseReadings[index]
            let reading = try unwrap(description.inspectDictionaryReading("reading-\(index)"), "missing reading match")
            let direct = clauses.usageRestrictionLinks.filter { $0.entryID == "entry-\(index % entries)" }
            let outcome: UsageCheck.Outcome = entry.language.id == "memory-a" ? .fits : .conflicts
            let checks = try description.checkSavedUsage(in: interpretation, language: entry.language)
            try require(reading.reading == interpretation.grammarReading && reading.uses.first?.usageLinks.map(\.link) == direct, "reading evidence")
            try require(checks.map(\.check.outcome) == Array(repeating: outcome, count: 4), "selection count or context judgment")
            try checks.enumerated().forEach { offset, check in
                let rule = "rule-\(offset)"
                try require(check.restriction.id == rule && check.links == direct.filter { $0.restrictionID == rule }, "selection scope")
            }
        }
        try require(description.inspectDictionaryEntry("absent") == nil && description.inspectDictionaryReading("absent") == nil &&
                    description.lookupDictionarySpelling("absent", in: "writing").isEmpty &&
                    description.lookupDictionarySpeech(["absent"]).readings.isEmpty, "miss controls")
    }

    static func load(_ url: URL) throws {
        let before = try ProcessSample()
        let clock = ContinuousClock()
        let start = clock.now
        let configuration = try LanguageConfiguration.load(from: url)
        let elapsed = milliseconds(start.duration(to: clock.now))
        let after = try withExtendedLifetime(configuration) { try ProcessSample() }
        try require(configuration.entries.count == 2, "load result")
        print([elapsed, after.cpu - before.cpu].map(String.init(describing:)).joined(separator: "\t")
              + "\t\(before.resident)\t\(after.resident)\t\(before.peak)\t\(after.peak)")
    }

    static func milliseconds(_ duration: Duration) -> Double {
        let components = duration.components
        return Double(components.seconds) * 1_000 + Double(components.attoseconds) / 1e15
    }

    static func project(_ url: URL) throws {
        let configuration = try LanguageConfiguration.load(from: url)
        let cases = try configuration.entries.map { entry in
            let description = try unwrap(entry.description, "projection description")
            let words = try unwrap(description.words, "projection vocabulary")
            let plain = description.readings.map { reading in
                PreparedGrammaticalReading(id: reading.id, languageID: reading.languageID, phrase: reading.phrase,
                                           words: reading.words.map { .init(id: $0.id) }, morphemes: reading.morphemes)
            }
            return (entry.language, words, description.readings, plain)
        }
        try (0..<6).forEach { sample in
            let order = sample.isMultiple(of: 2) ? [true, false] : [false, true]
            try order.forEach { linked in
                let clock = ContinuousClock()
                let start = clock.now
                let count = try cases.reduce(0) { count, row in
                    try (linked ? row.2 : row.3).reduce(count) { count, reading in
                        _ = try row.1.project(reading, in: row.0)
                        return count + 1
                    }
                }
                let elapsed = milliseconds(start.duration(to: clock.now))
                print("\(sample)\t\(linked ? "linked" : "unlinked")\t\(elapsed)\t\(count)")
            }
        }
    }
}

private struct ProcessSample {
    let cpu: Double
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
        self.cpu = Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec) * 1_000 +
            Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1_000
        self.peak = Int64(usage.ru_maxrss)
        self.resident = info.resident_size
    }
}

private struct ProfileFailure: Error {
    let message: String
}

private struct SchemaHeader: Decodable {
    let schemaVersion: Int
}

private func require(_ condition: Bool, _ message: String) throws {
    if !condition { throw ProfileFailure(message: message) }
}

private func unwrap<Value>(_ value: Value?, _ message: String) throws -> Value {
    guard let value else { throw ProfileFailure(message: message) }
    return value
}
