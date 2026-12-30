import Foundation
import LingvaKit

@main
struct IndependentAcceptance {
    static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try originalIsolates(root)
        try [["A", "B"], ["B", "A"]].forEach { order in
            let name = order.joined()
            let stems = ["text", "swapped", "control", "contradiction", "objectControl", "whole"]
            let sources = try stems.map { try load(root, $0 + "-" + name) }
            try zip(stems, sources).forEach { stem, base in
                let mask = stem == "whole" ? 3 : 0
                try roundTrip(base, "original-\(stem)-\(name)", matching: root.appendingPathComponent("\(stem)-\(name).json")) {
                    try verifyClause($0, stem, order, mask)
                }
            }
            try damaged(root.appendingPathComponent("bad-\(name).json"), order)
            try invalidCoverage(sources.last!)
            print("Original \(name) SOV woman → men, OSV man → women. Swapped B women → man. Fault isolation passed.")
            try (0..<16).forEach { mask in
                let prefix = "coverage-\(name)-\(mask)-"
                let variants = try sources.prefix(5).map { try rematerialize($0, mask) }
                let results = try zip(stems, variants).map { stem, entry in
                    try roundTrip(entry, prefix + stem) { try verifyClause($0, stem, order, mask) }
                }
                try onlyChanged(results[2], results[3], to: "dituzte")
                try onlyChanged(results[2], results[4], to: "synthetic-3sg-3sg")
                try wrongOwner(variants[0], results[0], order, mask)
                print("Verified \(name) mask=\(mask) text, B swap, control, A subject conflict, A object conflict, foreign role")
            }
        }
        print("PASS original 17 valid and 2 damaged files, 160 coverage configurations, 2 additional isolated controls")
        print("PASS 32 direct, 32 integrated and 32 damaged-link rejections, plus 2 original damaged files")
    }
}

private typealias Claim = WordStructure.WholeFormCoverage
private typealias Entry = LanguageConfiguration.Entry
private typealias R = PreparedGrammaticalReading

private let ids = ["first", "second", "predicate", "auxiliary"]
private let nouns = ["WOMAN", "MAN"]
private let text = "Emakumeak gizonak ikusi ditu"
private let variety = "eu-source-9-10"

private func load(_ root: URL, _ stem: String) throws -> Entry {
    let c = try LanguageConfiguration.load(from: root.appendingPathComponent(stem + ".json"))
    precondition(c.entries.count == 1 && c.entries[0].language.id == variety)
    return c.entries[0]
}

@discardableResult
private func roundTrip(
    _ entry: Entry, _ name: String, matching original: URL? = nil, verify: (Entry) throws -> Void
) throws -> URL {
    try verify(entry)
    let file = URL(fileURLWithPath: name + ".json")
    try LanguageConfiguration(entries: [entry]).save(to: file)
    let data = try Data(contentsOf: file)
    if let original {
        let frozen = try Data(contentsOf: original)
        precondition(frozen == data, name)
    }
    let fresh = try LanguageConfiguration.load(from: file)
    precondition(fresh.entries == [entry])
    try verify(fresh.entries[0])
    try fresh.save(to: file)
    let bytes = try Data(contentsOf: file)
    precondition(bytes == data)
    return file
}

private func originalIsolates(_ root: URL) throws {
    let original = try load(root, "isolated-I")
    let cases: [(String, R.Feature.Value?, Bool)] = [
        ("isolated-I", nil, false), ("probe-plural-false-detailed-false", nil, false),
        ("probe-plural-false-detailed-true", nil, true), ("probe-plural-true-detailed-false", .specified("plural"), false),
        ("probe-plural-true-detailed-true", .specified("plural"), true)
    ]
    try cases.forEach { name, number, detailed in
        let e = try load(root, name)
        try roundTrip(e, "original-" + name, matching: root.appendingPathComponent(name + ".json")) {
            try isolateQueries($0, number, detailed)
        }
    }
    try [R.Feature.Value.unknown, .specified("plural")].enumerated().forEach { index, value in
        let d = original.description!
        let old = d.readings[0]
        let reading = R(id: old.id, languageID: variety, phrase: old.phrase, words: [
            .withLexicalReference(id: "first", reference: old.words[0].lexicalReference!,
                                  features: ["number": .init(value: value)])
        ], morphemes: [])
        let c = d.wholeFormsByReadingID
        let writing = try WritingDescription.withWholeFormCoverage(
            language: original.language, words: d.words!, systems: d.writing!.systems,
            readings: [reading], links: d.writing!.links, wholeFormsByReadingID: c
        )
        let edited = try LanguageDescription.withWholeFormCoverage(
            language: original.language, clauses: d.clauses, readings: [reading], writing: writing, wholeFormsByReadingID: c
        )
        try roundTrip(Entry(language: original.language, description: edited), "isolated-edit-\(index)") {
            try isolateQueries($0, value, false)
        }
    }
    print("Isolated omitted / unknown both cells, both checks insufficient. Plural only pl.abs, number fits, case insufficient. No selection.")
}

private func isolateQueries(_ e: Entry, _ number: R.Feature.Value?, _ detailed: Bool) throws {
    let d = e.description!
    let words = d.words!
    let r = d.readings[0]
    let c = d.wholeFormsByReadingID[r.id] ?? []
    let plural = number == .specified("plural")
    precondition(r.words.count == 1 && d.clauseReadings.isEmpty)
    precondition(r.morphemes.isEmpty == !detailed)
    precondition(c.count == (detailed ? 0 : 1))
    let info = try words.inspectParadigmWithCoverage(on: "first", in: r, language: e.language, wholeForms: c)
    precondition(info.entry?.id == "WOMAN" && info.formID == "emakumeak" && info.selectedCell == nil)
    precondition(info.candidates.map(\.id) == (plural ? ["pl.abs"] : ["sg.erg", "pl.abs"]))
    precondition(d.lookupDictionarySpeech(["emakumeak"]).forms[0].candidateCells?.count == 2)
    if d.writing != nil {
        let match = d.lookupDictionarySpelling("Emakumeak", in: "latin")
        precondition(match.count == 1 && match[0].links.map(\.scope) == [.form])
        precondition(match[0].links[0].reading!.uses[0].cell == nil)
    }
    try ["number", "case"].forEach { key in
        let rule = words.featureRules["has-" + key]!
        let result = try words.checkFeaturesWithCoverage(rule, on: "first", in: r, language: e.language, wholeForms: c)
        let evidence = result.requirement.evidence
        let expected = key == "number" ? number : nil
        precondition(result.outcome == (key == "number" && plural ? .fits : .insufficientInformation))
        precondition(evidence == info.evidence[key] && evidence.cell == nil && evidence.form?.feature == nil)
        precondition(evidence.value == expected && evidence.occurrence.feature?.value == expected)
        precondition(evidence.occurrence.feature?.realization == (expected == nil ? nil : .unasserted))
        precondition(evidence.occurrence.path == ["words", "0", "features", key])
        if detailed {
            let old = try words.checkFeatures(rule, on: "first", in: r)
            precondition(old == result)
        }
    }
    try strictness(e, r, c, detailed ? nil : ["morphemes"])
}

private func strictness(_ e: Entry, _ r: R, _ claims: [Claim], _ prior: [String]?) throws {
    let words = e.description!.words!
    let first = claims.flatMap(\.spokenPositions).map(\.wordIndex).min()
    if let first {
        do {
            _ = try words.projectDetailed(r, in: e.language, wholeForms: claims)
            preconditionFailure("Missing segmentation overlooked")
        } catch let error as AnalyzedPhonologicalPhrase.ValidationError {
            precondition(error.path == ["forms", String(first)])
        }
    } else {
        _ = try words.projectDetailed(r, in: e.language, wholeForms: claims)
    }
    if let prior {
        try expectGrammar(prior) { _ = try words.inspectParadigm(on: "first", in: r) }
        try expectGrammar(prior) { _ = try words.checkFeatures(words.featureRules["has-number"]!, on: "first", in: r) }
    }
}

private func expectGrammar(_ path: [String], _ call: () throws -> Void) throws {
    do {
        try call()
        preconditionFailure("Missing validation failure at \(path)")
    } catch let error as Grammar.ValidationError {
        precondition(error.path == path, "Wanted \(path), got \(error)")
    }
}


private func copyInterpretation(_ old: ClauseReading, _ r: R, events: [ClauseReading.Event]? = nil) -> ClauseReading {
    ClauseReading.withConstructionSelections(
        grammarReading: r, clauses: old.clauses, phrases: old.phrases, events: events ?? old.events,
        participants: old.participants, wordOrder: old.wordOrder, constructionSelections: old.constructionSelections
    ).withMeaningSelections(eventBindings: old.eventBindings)
}

private func rematerialize(_ source: Entry, _ mask: Int) throws -> Entry {
    let desc = source.description!
    let original = desc.clauses!
    let lang = source.language
    let vocabulary = original.words
    let targets = ids.indices.filter { (1 << $0) & mask != 0 }
    let entries = vocabulary.entries.map { item -> WordEntry in
        if item.id != "AUX" { return item }
        // All three alternatives use the original opaque speech token. Its quality is outside the test.
        return .init(id: item.id, senses: item.senses, forms: item.forms.map {
            .init(id: $0.id, features: $0.features, phonologicalFormIDs: ["aux-material"])
        })
    }
    let words = try WordStructure.withFeatureRules(
        grammar: vocabulary.grammar, entries: entries, featureRules: vocabulary.featureRules.values.sorted { $0.id < $1.id }
    )
    let syntax = try ClauseStructure.withPatterns(
        words: words, relationIDs: original.relationIDs, roleIDs: original.roleIDs, clausePatterns: original.clausePatterns
    )
    var claims: [String: [Claim]] = [:]
    let interpretations = desc.clauseReadings.map { clause in
        let r = clause.grammarReading
        if !targets.isEmpty {
            claims[r.id] = targets.reversed().map { i in
                .init(grammaticalWordID: ids[i], spokenPositions: [.init(readingID: r.id, wordIndex: i)])
            }
        }
        let parts = r.morphemes.filter { occurrence in !targets.contains { ids[$0] == occurrence.grammaticalWordID } }
        let copy = R(id: r.id, languageID: r.languageID, phrase: r.phrase, words: r.words, morphemes: parts)
        return copyInterpretation(clause, copy)
    }
    let readings = interpretations.map(\.grammarReading)
    let writing = try desc.writing.map {
        try WritingDescription.withWholeFormCoverage(
            language: lang, words: words, systems: $0.systems, readings: readings,
            links: $0.links, wholeFormsByReadingID: claims
        )
    }
    let revised = try LanguageDescription.withWholeFormCoverage(
        language: lang, clauses: syntax, readings: readings, clauseReadings: interpretations,
        writing: writing, wholeFormsByReadingID: claims
    )
    return try Entry(language: lang, description: revised)
}

private func verifyClause(_ entry: Entry, _ stem: String, _ order: [String], _ mask: Int) throws {
    let d = entry.description!
    let words = d.words!
    precondition(d.clauseReadings.map(\.grammarReading.id) == order && d.readings.map(\.id) == order)
    if ["text", "swapped", "whole"].contains(stem) {
        let written = d.lookupDictionarySpelling(text, in: "latin")
        precondition(written.count == 1 && written[0].links.map(\.scope) == [.reading, .reading])
        precondition(written[0].links.map { $0.reading!.reading.id } == order)
        precondition(d.writing!.links(for: "one", in: "latin").map { $0.grammaticalReadingID! } == order)
    }
    try d.clauseReadings.forEach { row in
        let r = row.grammarReading
        let claims = d.wholeFormsByReadingID[r.id] ?? []
        let a = r.id == "A"
        let swapped = stem == "swapped" && !a
        let uses = d.inspectDictionaryReading(r.id)!.uses
        precondition(uses.map(\.entryID) == ["WOMAN", "MAN", "SEE", "AUX"])
        precondition(uses.map(\.word.id) == ids)
        let expectedAux = a && stem == "contradiction" ? "dituzte" :
            (a && stem == "objectControl" ? "synthetic-3sg-3sg" : "ditu")
        precondition(uses[3].form?.id == expectedAux)
        try ids.indices.forEach { i in
            let whole = (1 << i) & mask != 0
            let use = uses[i]
            precondition(use.morphemes.isEmpty == whole)
            precondition((use.wholeForm != nil) == whole)
            if whole { precondition(use.wholeForm!.spokenPositions == [.init(readingID: r.id, wordIndex: i)]) }
            if i >= 2 { return }
            let subject = (i == 0) == a
            let info = try words.inspectParadigmWithCoverage(on: ids[i], in: r, language: entry.language, wholeForms: claims)
            precondition(info.entry?.id == nouns[i] && info.selectedCell == use.cell && info.selectedCell != nil)
            precondition(info.candidates == [info.selectedCell!] && info.selectedCell!.id == (subject ? "sg.erg" : "pl.abs"))
            if !whole {
                let suffixes = subject ? ["det.sg", "erg"] : ["det.pl"]
                let spans = subject ? [0..<1, 1..<2, 2..<3] : [0..<1, 1..<3]
                precondition(use.morphemes.map(\.morphemeID) == [nouns[i].lowercased()] + suffixes)
                precondition(use.morphemes.flatMap(\.spans) == spans.map { .init(wordIndex: i, segments: $0) })
            }
            if mask == 0 {
                let old = try words.inspectParadigm(on: ids[i], in: r)
                precondition(old == info)
            }
            try ["case", "number", "person"].forEach { key in
                let value = key == "person" ? "third" :
                    (key == "case" ? (subject ? "ergative" : "absolutive") : (subject ? "singular" : "plural"))
                let answer = try words.checkFeaturesWithCoverage(
                    words.featureRules["has-" + key]!, on: ids[i], in: r, language: entry.language, wholeForms: claims
                )
                let evidence = answer.requirement.evidence
                precondition(answer.outcome == .fits && evidence == info.evidence[key])
                precondition(evidence.value == .specified(value) && evidence.cell?.value == value)
                precondition(evidence.occurrence.feature == nil && evidence.form?.feature == nil)
                precondition(evidence.cell?.path == ["entries", String(i), "paradigm", subject ? "0" : "1", "values", key])
            }
        }
        let syntax = try d.checkSavedConstructions(in: row, language: entry.language)
        precondition(syntax.count == 1 && syntax[0].syntax.outcome == .fits)
        let orders = syntax[0].syntax.clause.orderAlternatives
        precondition(orders.map(\.id) == ["SOV", "OSV"])
        precondition(orders.map(\.outcome) == (a ? [.fits, .conflicts] : [.conflicts, .fits]))
        let meanings = try d.resolveSavedMeanings(in: row, language: entry.language).eventMeanings
        precondition(meanings.count == 1 && meanings[0].event.id == "event")
        let event = meanings[0]
        precondition(event.predicate == .word(word: uses[2].word, sense: .init(id: "visual", gloss: "see")))
        let semanticRoles = ["perceiver", "perceived"].map { id in event.roles.first { $0.role.roleID == id }! }
        let persons = semanticRoles.map { $0.participant.label! }
        precondition(persons == (a ? ["woman", "men"] : (swapped ? ["women", "man"] : ["man", "women"])))
        let expectedIDs = a ? ["aFirst", "aSecond"] : (swapped ? ["bFirst", "bSecond"] : ["bSecond", "bFirst"])
        precondition(semanticRoles.map { $0.argument!.id } == expectedIDs)
        precondition(event.clause.arguments.count == 2)
        try event.clause.arguments.forEach { argument in
            let i: Int
            switch argument.realization {
            case let .overt(.word(token)): i = ids.firstIndex(of: token)!
            default: preconditionFailure("Unbound argument")
            }
            precondition(i < 2 && argument.relationID == ((i == 0) == a ? "subject" : "object"))
            try agreement(entry, row, argument.relationID, i, stem)
        }
        let strictPath = mask == 15 ? ["morphemes"] : (mask == 0 ? nil : ["words", String(mask.trailingZeroBitCount), "lexicalReference", "formID"])
        try strictness(entry, r, claims, strictPath)
    }
}

private func agreement(_ e: Entry, _ row: ClauseReading, _ relation: String, _ index: Int, _ stem: String) throws {
    let r = row.grammarReading
    let words = e.description!.words!
    let c = e.description!.wholeFormsByReadingID[r.id] ?? []
    let slots = row.constructionSelections[0].assignment.slots
    let target: String
    switch slots.first(where: { $0.slotID == "auxiliary" })!.occurrences[0] {
    case let .member(.word(id)): target = id
    default: preconditionFailure("No auxiliary")
    }
    precondition(target == "auxiliary")
    try ["number", "person"].forEach { key in
        let category = relation + "-" + key
        let rule = words.featureRules["has-" + category]!
        let pairs = (key == "number" ? ["singular", "plural"] : ["third"]).map { WordStructure.FeaturePair(left: $0, right: $0) }
        let a = r.id == "A"
        let subject = relation == "subject"
        let conflict = a && key == "number" && (subject ? stem == "contradiction" : stem == "objectControl")
        let source = key == "person" ? "third" : (subject ? "singular" : "plural")
        let supplied = conflict ? (subject ? "plural" : "singular") : source
        let auxIndex = a && stem == "contradiction" ? "1" : (a && stem == "objectControl" ? "2" : "0")
        let comparison = WordStructure.FeatureComparison(
            left: .init(wordID: ids[index], category: key), right: .init(wordID: target, category: category),
            relationship: .sameGroup, pairs: pairs
        )
        let result = try words.checkFeaturesWithCoverage(rule, on: target, in: r, comparison: comparison,
                                                        language: e.language, wholeForms: c)
        let pair = result.comparison!
        precondition(result.outcome == (conflict ? .conflicts : .fits) && result.outcome == pair.outcome)
        precondition(result.requirement.outcome == .fits && pair.left.value == .specified(source))
        precondition(pair.left.cell?.value == source && pair.right.value == .specified(supplied))
        precondition(pair.left.cell?.path == ["entries", String(index), "paradigm", subject ? "0" : "1", "values", key])
        precondition(pair.right.form?.path == ["entries", "3", "forms", auxIndex, "features", category])
        precondition(pair.right.form?.feature?.value == .specified(supplied) && pair.right.occurrence.feature == nil)
        if c.isEmpty {
            let legacy = try words.checkFeatures(rule, on: target, in: r, comparison: comparison)
            precondition(legacy == result)
        }
    }
}

private func onlyChanged(_ original: URL, _ changed: URL, to: String) throws {
    let source = try String(contentsOf: original, encoding: .utf8)
    let target = try String(contentsOf: changed, encoding: .utf8)
    let new = "\"formID\" : \"\(to)\""
    precondition(target.components(separatedBy: new).count == 2)
    precondition(source == target.replacingOccurrences(of: new, with: #""formID" : "ditu""#))
}

private func wrongOwner(_ source: Entry, _ url: URL, _ order: [String], _ mask: Int) throws {
    let d = source.description!
    var rows = d.clauseReadings
    let i = order.firstIndex(of: "A")!
    let a = rows[i]
    var roles = a.events[0].roles
    precondition(roles[0].argumentID == "aFirst")
    roles[0] = .init(roleID: roles[0].roleID, participantID: roles[0].participantID, argumentID: "bSecond")
    let event = ClauseReading.Event(id: "event", clauseID: "clause", roles: roles)
    rows[i] = copyInterpretation(a, a.grammarReading, events: [event])
    try expectGrammar(["events", "0", "roles", "0", "argumentID"]) {
        try d.clauses!.validateCoverage(of: rows[i], in: source.language, wholeForms: d.wholeFormsByReadingID["A"] ?? [])
    }
    try rejectRole([], order) {
        _ = try LanguageDescription.withWholeFormCoverage(
            language: source.language, clauses: d.clauses, readings: d.readings, clauseReadings: rows,
            writing: d.writing, wholeFormsByReadingID: d.wholeFormsByReadingID
        )
    }
    let bytes = try String(contentsOf: url, encoding: .utf8)
    let old = #""argumentID" : "aFirst""#
    precondition(bytes.components(separatedBy: old).count == 2)
    let bad = URL(fileURLWithPath: "foreign-\(order.joined())-\(mask).json")
    try bytes.replacingOccurrences(of: old, with: #""argumentID" : "bSecond""#).write(to: bad, atomically: true, encoding: .utf8)
    try damaged(bad, order)
}

private func damaged(_ url: URL, _ order: [String]) throws {
    try rejectRole(["data"], order) { _ = try LanguageConfiguration.load(from: url) }
}

private func rejectRole(_ prefix: [String], _ order: [String], _ call: () throws -> Void) throws {
    do {
        try call()
        preconditionFailure("Accepted foreign role target")
    } catch LanguageConfigurationError.invalidField(let owner, let path, _) {
        let i = String(order.firstIndex(of: "A")!)
        precondition(owner == variety)
        precondition(path == prefix + ["description", "clauseReadings", i, "events", "0", "roles", "0", "argumentID"])
    }
}

private func invalidCoverage(_ e: Entry) throws {
    let d = e.description!
    let words = d.words!
    try d.readings.forEach { r in
        let valid = d.wholeFormsByReadingID[r.id]!
        let foreign = Claim(grammaticalWordID: "first", spokenPositions: [.init(readingID: r.id == "A" ? "B" : "A", wordIndex: 0)])
        let overlap = Claim(grammaticalWordID: "first", spokenPositions: [.init(readingID: r.id, wordIndex: 2)])
        let duplicate = Claim(grammaticalWordID: "second", spokenPositions: valid[0].spokenPositions)
        let swapped = Claim(grammaticalWordID: "first", spokenPositions: valid[1].spokenPositions)
        let path = ["wholeForms", "0", "spokenPositions", "0"]
        let lexical = ["words", "0", "lexicalReference", "formID"]
        let controls: [([Claim], [String])] = [
            ([], lexical), ([foreign, valid[1]], path + ["readingID"]), ([overlap, valid[1]], path),
            ([valid[0], duplicate], ["wholeForms", "1", "spokenPositions", "0"]), ([swapped, duplicate], lexical),
            (valid + [valid[1]], ["wholeForms", "2", "grammaticalWordID"])
        ]
        try controls.forEach { claims, path in
            try expectGrammar(path) { try words.validateCoverage(of: r, in: e.language, wholeForms: claims) }
            try expectGrammar(path) {
                _ = try words.inspectParadigmWithCoverage(on: "foreign", in: r, language: e.language, wholeForms: claims)
            }
            try expectGrammar(path) {
                _ = try words.checkFeaturesWithCoverage(
                    .init(id: "bad-rule", require: "undeclared"), on: "foreign", in: r, language: e.language, wholeForms: claims
                )
            }
        }
        let conflicting = R.Word.withLexicalReference(
            id: "first", reference: r.words[0].lexicalReference!,
            features: ["number": .init(value: .specified(r.id == "A" ? "plural" : "singular"))]
        )
        let broken = R(id: r.id, languageID: variety, phrase: r.phrase, words: [conflicting] + r.words.dropFirst(), morphemes: r.morphemes)
        try expectGrammar(["words", "0", "features", "number", "value"]) {
            _ = try words.inspectParadigmWithCoverage(on: "second", in: broken, language: e.language, wholeForms: valid)
        }
        try expectGrammar(["words", "0", "features", "number", "value"]) {
            _ = try words.checkFeaturesWithCoverage(words.featureRules["has-number"]!, on: "second", in: broken, language: e.language, wholeForms: valid)
        }
    }
}
