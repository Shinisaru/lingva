import Foundation
import LingvaKit

@main
struct Holdout {
    static func main() throws {
        try [["A", "B"], ["B", "A"]].forEach { order in
            let base = try roundtrip(.text, order)
            try wrongOwner(base, order)
            _ = try roundtrip(.swapped, order)
            _ = try roundtrip(.whole, order)
            let control = try roundtrip(.control, order)
            let changed = try roundtrip(.contradiction, order)
            let objectChanged = try roundtrip(.objectControl, order)
            try onlySelectedAuxiliaryChanged(control, changed, to: "dituzte")
            try onlySelectedAuxiliaryChanged(control, objectChanged, to: "synthetic-3sg-3sg")
        }
        _ = try roundtrip(.isolated, ["I"])
        try [false, true].forEach { try isolateCoverage(plural: $0) }
        print("PASS 17 valid files with reload and repeat save, 2 damaged files, 2 direct and 2 integrated owner rejections")
        print("GAP The detailed query methods cannot evaluate the unsegmented uses. See report.md.")
    }
}

private enum Fixture: String {
    case text, swapped, whole, control, contradiction, objectControl, isolated
}

private typealias R = PreparedGrammaticalReading
private typealias Entry = LanguageConfiguration.Entry
private typealias Coverage = WordStructure.WholeFormCoverage

private let variety = "eu-source-9-10"
private let sentence = "Emakumeak gizonak ikusi ditu"
private let relations = ["subject", "object"]
private let ids = ["first", "second", "predicate", "auxiliary"]
private let entries = ["WOMAN", "MAN", "SEE", "AUX"]
private let forms = ["emakumeak", "gizonak", "ikusi", "aux-material"]
private let bundles = [
    "sg.erg": ["number": "singular", "case": "ergative", "person": "third"],
    "pl.abs": ["number": "plural", "case": "absolutive", "person": "third"]
]

private func language() throws -> Language {
    // Abstract coverage tokens. Each nominal has a stem token and two ending tokens.
    let quality = Vowel.Quality(height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
    let placeholder = Phoneme(id: "X", kind: .vowel(.init(initialQuality: quality)), phonation: .modal,
                              nasality: .oral, quantity: .unmarked)
    let inventory = try Phonology(phonemes: ["X": placeholder])
    let spoken = try forms.enumerated().map { index, id in
        let form = try PhonologicalForm(id: id, syllables: Array(
            repeating: .init(nucleus: ["X"], stress: .unannotated), count: index < 2 ? 3 : 1
        ))
        return (id, form)
    }
    return try Language(id: variety, name: "Basque ambiguity excerpt",
                        phonologicalForms: Dictionary(uniqueKeysWithValues: spoken), phonology: inventory)
}

private func clauses() throws -> ClauseStructure {
    let roles = ["nominal"] + relations
    let categorySpec = roles.flatMap { role in
        ["number", "person"].map { key in (role, key, key == "number" ? ["singular", "plural"] : ["third"]) }
    } + [("nominal", "case", ["ergative", "absolutive"])]
    let selections: [Grammar.CategorySelection] = categorySpec.map { role, key, values in
        let shared = GrammaticalCatalog.CategoryKey.builtIn(key)
        return .init(localID: role == "nominal" ? key : role + "-" + key,
                     shared: shared, role: role, scope: "see",
                     values: values.map { .init(localID: $0, shared: shared.builtInValue($0)) })
    }
    let categories = Dictionary(uniqueKeysWithValues: selections.map { ($0.localID, Set($0.values.map(\.localID))) })
    let grammar = try Grammar.withCatalog(
        languageID: variety, categories: categories,
        morphemes: ["woman", "man", "det.sg", "erg", "det.pl", "see", "aux"].map { .init(id: $0) },
        catalog: .builtIn, selections: selections
    )
    let nominals = [0, 1].map { i in
        WordEntry.withParadigm(id: entries[i], senses: [.init(id: "noun", gloss: entries[i].lowercased())],
            forms: [.init(id: forms[i], phonologicalFormIDs: [forms[i]])],
            cells: ["sg.erg", "pl.abs"].map { .init(id: $0, values: bundles[$0]!, formIDs: [forms[i]]) })
    }
    let verb = WordEntry(id: "SEE", senses: [.init(id: "visual", gloss: "see")],
                         forms: [.init(id: "ikusi", phonologicalFormIDs: ["ikusi"])])
    // No repeated number assertions in any word, construction or event.
    let alternatives = [("ditu", "singular", "plural"), ("dituzte", "plural", "plural"),
                        ("synthetic-3sg-3sg", "singular", "singular")]
    let auxiliary = WordEntry(id: "AUX", senses: [], forms: alternatives.map { form, subject, object in
        WordForm(id: form, features: [
            "subject-number": .init(value: .specified(subject)), "object-number": .init(value: .specified(object)),
            "subject-person": .init(value: .specified("third")), "object-person": .init(value: .specified("third"))
        ])
    })
    let rules = categories.keys.sorted().map { WordStructure.FeatureRule(id: "has-" + $0, require: $0) }
    let words = try WordStructure.withFeatureRules(grammar: grammar, entries: nominals + [verb, auxiliary], featureRules: rules)
    let alternativesOrder: [ClauseStructure.OrderAlternative] = [("SOV", "subject", "object"), ("OSV", "object", "subject")].map {
        name, first, second in
        .init(id: name, constraints: [
            .init(earlierSlotID: first, laterSlotID: second),
            .init(earlierSlotID: second, laterSlotID: "predicate"),
            .init(earlierSlotID: "predicate", laterSlotID: "auxiliary")
        ])
    }
    let pattern = ClauseStructure.ClausePattern(id: "see", form: .declarative, slots: [
        .init(id: "subject", allowedFillers: [.lexicalEntry("MAN"), .lexicalEntry("WOMAN")], relationID: "subject"),
        .init(id: "object", allowedFillers: [.lexicalEntry("MAN"), .lexicalEntry("WOMAN")], relationID: "object"),
        .init(id: "predicate", allowedFillers: [.lexicalEntry("SEE")]),
        .init(id: "auxiliary", allowedFillers: [.lexicalEntry("AUX")])
    ], orderAlternatives: alternativesOrder)
    return try ClauseStructure.withPatterns(words: words, relationIDs: Set(relations), roleIDs: ["perceiver", "perceived"],
                                            clausePatterns: [pattern])
}

private func prepared(_ id: String, _ fixture: Fixture) throws -> R {
    let firstSubject = id == "A"
    let auxiliary: String
    switch (fixture, firstSubject) {
    case (.contradiction, true): auxiliary = "dituzte"
    case (.objectControl, true): auxiliary = "synthetic-3sg-3sg"
    default: auxiliary = "ditu"
    }
    let isolated = fixture == .isolated
    let phrase = try PhonologicalPhrase(id: "sample", forms: isolated ? [forms[0]] : forms,
                                        boundaries: isolated ? [] : [.word, .word, .word])
    let words: [R.Word] = isolated ? [
        .withLexicalReference(id: "first", reference: .init(entryID: "WOMAN", formID: forms[0]))
    ] : [
        .withLexicalReference(id: "first", reference: .selectingCell(
            entryID: "WOMAN", cellID: firstSubject ? "sg.erg" : "pl.abs", formID: forms[0])),
        .withLexicalReference(id: "second", reference: .selectingCell(
            entryID: "MAN", cellID: firstSubject ? "pl.abs" : "sg.erg", formID: forms[1])),
        .withLexicalReference(id: "predicate", reference: .init(entryID: "SEE", formID: "ikusi", senseID: "visual")),
        .withLexicalReference(id: "auxiliary", reference: .init(entryID: "AUX", formID: auxiliary))
    ]
    func unit(_ index: Int, _ key: String, _ range: Range<Int>) -> R.MorphemeOccurrence {
        .init(id: ids[index] + "-" + key, morphemeID: key, grammaticalWordID: ids[index],
              spans: [.init(wordIndex: index, segments: range)])
    }
    var parts: [R.MorphemeOccurrence] = []
    if !isolated {
        if fixture != .whole {
            parts = [0, 1].flatMap { i in
                let ending = (i == 0) == firstSubject ? [unit(i, "det.sg", 1..<2), unit(i, "erg", 2..<3)]
                                                      : [unit(i, "det.pl", 1..<3)]
                return [unit(i, i == 0 ? "woman" : "man", 0..<1)] + ending
            }
        }
        parts += [unit(2, "see", 0..<1), unit(3, "aux", 0..<1)]
    }
    return .init(id: id, languageID: variety, phrase: phrase, words: words, morphemes: parts)
}

private func interpret(_ reading: R, _ fixture: Fixture, broken: Bool = false) -> ClauseReading {
    let a = reading.id == "A"
    let first = a ? "aFirst" : "bFirst"
    let second = a ? "aSecond" : "bSecond"
    let clause = ClauseReading.Clause(id: "clause", predicateWordID: "predicate", phraseID: "sentence", arguments: [
        .init(id: first, relationID: a ? "subject" : "object", realization: .overt(.word("first"))),
        .init(id: second, relationID: a ? "object" : "subject", realization: .overt(.word("second")))
    ], argumentsComplete: true)
    let assignment = ClauseStructure.ConstructionAssignment(clauseID: "clause", form: .declarative, slots: [
        .init(slotID: "subject", occurrences: [.argument(a ? first : second)]),
        .init(slotID: "object", occurrences: [.argument(a ? second : first)]),
        .init(slotID: "predicate", occurrences: [.member(.word("predicate"))]),
        .init(slotID: "auxiliary", occurrences: [.member(.word("auxiliary"))])
    ])
    let swapped = fixture == .swapped && !a
    let event = ClauseReading.Event(id: "event", clauseID: "clause", roles: [
        .init(roleID: swapped ? "perceived" : "perceiver", participantID: "one",
              argumentID: broken && a ? "bSecond" : (a ? first : second)),
        .init(roleID: swapped ? "perceiver" : "perceived", participantID: "group", argumentID: a ? second : first)
    ])
    let result = ClauseReading.withConstructionSelections(
        grammarReading: reading, clauses: [clause], phrases: [.init(id: "sentence", members: ids.map { .word($0) })],
        events: [event], participants: [.init(id: "one", label: a ? "woman" : "man"), .init(id: "group", label: a ? "men" : "women")],
        wordOrder: ids, constructionSelections: [.init(patternID: "see", assignment: assignment)]
    )
    return result.withMeaningSelections(expressionUses: [], eventBindings: [
        .init(eventID: "event", predicate: .word(wordID: "predicate", senseID: "visual"))
    ])
}

private func build(_ fixture: Fixture, _ order: [String], broken: Bool = false) throws -> Entry {
    let language = try language()
    let syntax = try clauses()
    let readings = try order.map { try prepared($0, fixture) }
    let interpretations = fixture == .isolated ? [] : readings.map { interpret($0, fixture, broken: broken) }
    var coverage: [String: [Coverage]] = [:]
    if fixture == .isolated || fixture == .whole {
        readings.forEach { reading in
            coverage[reading.id] = (fixture == .isolated ? [0] : [0, 1]).map { i in
                .init(grammaticalWordID: ids[i], spokenPositions: [.init(readingID: reading.id, wordIndex: i)])
            }
        }
    }
    let writing: WritingDescription?
    switch fixture {
    case .text, .swapped, .whole, .isolated:
        let spelling = WritingSystem.Spelling(id: "one", text: fixture == .isolated ? "Emakumeak" : sentence)
        writing = try .withWholeFormCoverage(
            language: language, words: syntax.words, systems: [.init(id: "latin", spellings: [spelling])],
            readings: readings, links: readings.map { r in
                .init(id: "link-" + r.id, systemID: "latin", spellingID: "one", spokenFormIDs: r.phrase.forms,
                      grammaticalReadingID: r.id)
            }, wholeFormsByReadingID: coverage
        )
    default: writing = nil
    }
    let description = try LanguageDescription.withWholeFormCoverage(
        language: language, clauses: syntax, readings: readings, clauseReadings: interpretations,
        writing: writing, wholeFormsByReadingID: coverage
    )
    return try .init(language: language, description: description)
}

private func pairs(_ key: String) -> [WordStructure.FeaturePair] {
    (key == "number" ? ["singular", "plural"] : ["third"]).map { .init(left: $0, right: $0) }
}

private func word(_ argument: ClauseReading.Argument) -> String {
    switch argument.realization {
    case let .overt(.word(id)): return id
    default: preconditionFailure("Expected direct overt argument")
    }
}

private func checkAgreement(
    _ reading: ClauseReading, _ fixture: Fixture, _ words: WordStructure, _ argument: ClauseReading.Argument
) throws -> String {
    let source = word(argument)
    let target: String
    switch reading.constructionSelections[0].assignment.slots.first(where: { $0.slotID == "auxiliary" })!.occurrences[0] {
    case let .member(.word(id)): target = id
    default: preconditionFailure("Expected assigned auxiliary")
    }
    let relation = argument.relationID
    let a = reading.grammarReading.id == "A"
    let results = try ["number", "person"].map { key -> String in
        let rhs = relation + "-" + key
        let result = try words.checkFeatures(
            words.featureRules["has-" + rhs]!, on: target, in: reading.grammarReading,
            comparison: .init(left: .init(wordID: source, category: key), right: .init(wordID: target, category: rhs),
                              relationship: .sameGroup, pairs: pairs(key))
        )
        let compared = result.comparison!
        let bad = a && key == "number" && ((fixture == .contradiction && relation == "subject") ||
                                          (fixture == .objectControl && relation == "object"))
        let expected = key == "person" ? "third" : (relation == "subject" ? "singular" : "plural")
        let actual = bad ? (expected == "singular" ? "plural" : "singular") : expected
        precondition(result.outcome == (bad ? .conflicts : .fits) && result.outcome == compared.outcome)
        precondition(result.requirement.outcome == .fits)
        precondition(compared.left.cell?.value == expected && compared.left.value == .specified(expected))
        precondition(compared.right.form?.feature?.value == .specified(actual) && compared.right.value == .specified(actual))
        precondition(compared.left.occurrence.feature == nil && compared.right.occurrence.feature == nil)
        let path = bad ? " (\(compared.left.cell!.path.joined(separator: "/")) vs \(compared.right.form!.path.joined(separator: "/")))" : ""
        return "\(key) \(expected)/\(actual) \(result.outcome)\(path)"
    }
    return relation + " " + source + " " + results.joined(separator: " ")
}

private func inspect(_ entry: Entry, _ fixture: Fixture, _ order: [String]) throws -> [String] {
    let desc = entry.description!
    let words = desc.words!
    precondition(desc.readings.map(\.id) == order)
    if [.text, .swapped, .whole, .isolated].contains(fixture) {
        let text = fixture == .isolated ? "Emakumeak" : sentence
        let matches = desc.lookupDictionarySpelling(text, in: "latin")
        precondition(matches.count == 1 && matches[0].links.count == order.count)
        precondition(Set(matches[0].links.compactMap { $0.reading?.reading.id }) == Set(order))
        precondition(matches[0].links.allSatisfy { $0.scope == (fixture == .isolated ? .form : .reading) && $0.link.grammaticalReadingID == $0.reading?.reading.id })
        let linked = desc.writing!.links(for: "one", in: "latin")
        precondition(linked.count == order.count && Set(linked.compactMap(\.grammaticalReadingID)) == Set(order))
    }
    if fixture == .isolated { return try partial(desc) }
    precondition(desc.clauseReadings.map(\.grammarReading.id) == order)
    return try desc.clauseReadings.map { interpretation in
        let r = interpretation.grammarReading
        let a = r.id == "A"
        let uses = desc.inspectDictionaryReading(r.id)!.uses
        precondition(uses.map(\.entryID) == entries && uses.map(\.word.id) == ids)
        precondition(r.phrase.forms == forms)
        let cells = a ? ["sg.erg", "pl.abs"] : ["pl.abs", "sg.erg"]
        try [0, 1].forEach { i in
            let use = uses[i]
            precondition(use.cell?.id == cells[i] && use.cell?.values == bundles[cells[i]])
            let available = desc.lookupDictionarySpeech([forms[i]]).forms
            precondition(available.count == 1 && available[0].entryID == entries[i])
            precondition(available[0].candidateCells?.map(\.id) == ["sg.erg", "pl.abs"])
            if fixture == .whole {
                precondition(use.wholeForm?.spokenPositions == [.init(readingID: r.id, wordIndex: i)])
                precondition(use.morphemes.isEmpty && use.form?.morphemes == nil)
            } else {
                let inspection = try words.inspectParadigm(on: ids[i], in: r)
                precondition(inspection.selectedCell == use.cell && inspection.candidates == [use.cell!])
                let sg = cells[i] == "sg.erg"
                let suffixes = sg ? ["det.sg", "erg"] : ["det.pl"]
                let spans = sg ? [0..<1, 1..<2, 2..<3] : [0..<1, 1..<3]
                precondition(use.morphemes.map(\.morphemeID) == [entries[i].lowercased()] + suffixes)
                precondition(use.morphemes.flatMap(\.spans) == spans.map { R.Span(wordIndex: i, segments: $0) })
            }
        }
        let checks = try desc.checkSavedConstructions(in: interpretation, language: entry.language)
        precondition(checks.count == 1 && checks[0].syntax.outcome == .fits)
        let orders = checks[0].syntax.clause.orderAlternatives
        precondition(orders.map(\.id) == ["SOV", "OSV"])
        precondition(orders.map(\.outcome) == (a ? [.fits, .conflicts] : [.conflicts, .fits]))
        let result = try desc.resolveSavedMeanings(in: interpretation, language: entry.language)
        precondition(result.eventMeanings.count == 1)
        let event = result.eventMeanings[0]
        precondition(event.event.id == "event")
        precondition(event.predicate == .word(word: uses[2].word, sense: .init(id: "visual", gloss: "see")))
        let subject = event.clause.arguments.first { $0.relationID == "subject" }!
        let object = event.clause.arguments.first { $0.relationID == "object" }!
        precondition(word(subject) == (a ? "first" : "second") && word(object) == (a ? "second" : "first"))
        precondition(event.roles.map(\.argument) == [subject, object])
        let labels = ["perceiver", "perceived"].map { role -> String in
            let binding = event.roles.first { $0.role.roleID == role }!
            let participant = binding.participant.label!
            let use = uses.first { $0.word.id == word(binding.argument!) }!
            let labelsByEntry = ["WOMAN": ["singular": "woman", "plural": "women"], "MAN": ["singular": "man", "plural": "men"]]
            precondition(participant == labelsByEntry[use.entryID]![use.cell!.values["number"]!])
            return participant
        }
        precondition(labels == (a ? ["woman", "men"] : (fixture == .swapped ? ["women", "man"] : ["man", "women"])))
        let check: String
        if fixture == .whole {
            let probes = try probeLegacyCalls(words, r)
            do {
                _ = try checkAgreement(interpretation, fixture, words, subject)
                check = "subject comparison succeeded " + probes
            } catch let e as Grammar.ValidationError {
                check = "subject comparison throws " + e.path.joined(separator: "/") + " " + probes
            }
        } else {
            check = try [subject, object].map { try checkAgreement(interpretation, fixture, words, $0) }.joined(separator: ", ")
        }
        return "\(r.id) \(cells.joined(separator: " ")) \(orders.first { $0.outcome == .fits }!.id) \(uses[3].form!.id) \(check) SEE \(labels.joined(separator: " -> "))"
    }
}

private func partial(_ desc: LanguageDescription) throws -> [String] {
    let r = desc.readings[0]
    let selected = desc.inspectDictionaryReading(r.id)!.uses
    precondition(desc.clauseReadings.isEmpty && selected.count == 1)
    let use = selected[0]
    precondition(use.cell == nil && use.word.lexicalReference?.cellID == nil && use.entryID == "WOMAN")
    precondition(use.word.features.isEmpty && use.form!.features.isEmpty)
    precondition(use.morphemes.isEmpty && use.form!.morphemes == nil && use.wholeForm != nil)
    let forms = desc.lookupDictionarySpeech(r.phrase.forms).forms
    precondition(forms.count == 1 && forms[0].entryID == use.entryID && forms[0].form == use.form)
    let candidates = forms[0].candidateCells!
    precondition(candidates.map(\.id) == ["sg.erg", "pl.abs"] && candidates.allSatisfy { bundles[$0.id] == $0.values })
    return ["I WOMAN cell=nil forms=1 candidates=sg.erg/pl.abs no arguments or segmentation " + (try probeLegacyCalls(desc.words!, r))]
}

private func probeLegacyCalls(_ words: WordStructure, _ r: R) throws -> String {
    func attempt<T>(_ run: () throws -> T) throws -> String {
        do { return String(describing: try run()) }
        catch let e as Grammar.ValidationError { return "throws " + e.path.joined(separator: "/") + " " + e.reason }
    }
    let inspect = try attempt { try words.inspectParadigm(on: "first", in: r).selectedCell?.id ?? "nil" }
    let rules = try ["case", "number"].map { category in
        let outcome = try attempt { try words.checkFeatures(words.featureRules["has-" + category]!, on: "first", in: r).outcome }
        return category + "=" + outcome
    }
    return "inspectParadigm=" + inspect + " " + rules.joined(separator: " ")
}


private func roundtrip(_ fixture: Fixture, _ order: [String]) throws -> URL {
    let entry = try build(fixture, order)
    let before = try inspect(entry, fixture, order)
    let url = URL(fileURLWithPath: fixture.rawValue + "-" + order.joined() + ".json")
    try LanguageConfiguration(entries: [entry]).save(to: url)
    let bytes = try Data(contentsOf: url)
    let reopened = try LanguageConfiguration.load(from: url)
    precondition(reopened.entries == [entry])
    let after = try inspect(reopened.entries[0], fixture, order)
    precondition(after == before)
    try reopened.save(to: url)
    let again = try Data(contentsOf: url)
    precondition(again == bytes)
    print("PASS \(url.lastPathComponent) \(bytes.count) bytes. Before = after.")
    after.forEach { print("  " + $0) }
    return url
}

private func wrongOwner(_ base: URL, _ order: [String]) throws {
    let tail = ["events", "0", "roles", "0", "argumentID"]
    let index = order.firstIndex(of: "A")!
    let original = try build(.text, order)
    let malformed = interpret(original.description!.readings[index], .text, broken: true)
    do {
        try original.description!.clauses!.validate(malformed)
        preconditionFailure("Accepted foreign role target")
    } catch let error as Grammar.ValidationError {
        precondition(error.path == tail)
        print("  Direct rejection at \(error.path.joined(separator: "/"))")
    }
    func reject(_ action: () throws -> Void, load: Bool) throws {
        do {
            try action()
            preconditionFailure("Accepted foreign role target")
        } catch LanguageConfigurationError.invalidField(let owner, let path, let reason) {
            print("  Rejected load=\(load) \(owner ?? "-") \(path.joined(separator: "/")) \(reason)")
            precondition(owner == variety)
            let expected = ["description", "clauseReadings", String(index)] + tail
            precondition(path == (load ? ["data"] + expected : expected))
        }
    }
    try reject({ _ = try build(.text, order, broken: true) }, load: false)
    let text = try String(contentsOf: base, encoding: .utf8)
    let old = #""argumentID" : "aFirst""#
    let new = #""argumentID" : "bSecond""#
    precondition(text.components(separatedBy: old).count == 2)
    let url = URL(fileURLWithPath: "bad-" + order.joined() + ".json")
    try text.replacingOccurrences(of: old, with: new).write(to: url, atomically: true, encoding: .utf8)
    try reject({ _ = try LanguageConfiguration.load(from: url) }, load: true)
}

private func onlySelectedAuxiliaryChanged(_ original: URL, _ changed: URL, to: String) throws {
    let before = try String(contentsOf: original, encoding: .utf8)
    let after = try String(contentsOf: changed, encoding: .utf8)
    let old = #""formID" : "ditu""#
    let new = "\"formID\" : \"\(to)\""
    precondition(after.components(separatedBy: new).count == 2)
    precondition(before == after.replacingOccurrences(of: new, with: old))
    print("  Only the A auxiliary formID changed to \(to)")
}

// Synthetic isolation pair. A single whole-string occurrence here is a mechanical
// detailed control only. Neither unsegmented test relies on that occurrence.
private func isolateCoverage(plural: Bool) throws {
    let source = try build(.isolated, ["I"])
    let language = source.language
    let words = source.description!.words!
    let original = source.description!.readings[0]
    let reference = original.words[0].lexicalReference!
    let token = R.Word.withLexicalReference(
        id: "first", reference: reference, features: plural ? ["number": .init(value: .specified("plural"))] : [:]
    )
    try [false, true].forEach { detailed in
        let reading = R(id: "I", languageID: variety, phrase: original.phrase, words: [token], morphemes: detailed ? [
            .init(id: "mechanical-control", morphemeID: "woman", grammaticalWordID: "first",
                  spans: [.init(wordIndex: 0, segments: 0..<3)])
        ] : [])
        let claims = detailed ? [:] : source.description!.wholeFormsByReadingID
        let description = try LanguageDescription.withWholeFormCoverage(
            language: language, words: words, readings: [reading], wholeFormsByReadingID: claims
        )
        let entry = try Entry(language: language, description: description)
        let file = URL(fileURLWithPath: "probe-plural-\(plural)-detailed-\(detailed).json")
        try LanguageConfiguration(entries: [entry]).save(to: file)
        let bytes = try Data(contentsOf: file)
        let saved = try LanguageConfiguration.load(from: file)
        precondition(saved.entries == [entry])
        try saved.save(to: file)
        let bytesAgain = try Data(contentsOf: file)
        precondition(bytesAgain == bytes)
        let log = try [description, saved.entries[0].description!].map { description in
            let words = description.words!
            let r = description.readings[0]
            let use = description.inspectDictionaryReading("I")!.uses[0]
            let links = description.lookupDictionarySpeech(r.phrase.forms).forms[0].candidateCells!
            precondition(use.cell == nil && links.map(\.id) == ["sg.erg", "pl.abs"])
            precondition(use.word.features["number"]?.value == (plural ? .specified("plural") : nil))
            if detailed {
                let info = try words.inspectParadigm(on: "first", in: r)
                let expected = plural ? ["pl.abs"] : ["sg.erg", "pl.abs"]
                precondition(info.candidates.map(\.id) == expected && info.selectedCell == nil)
                let number = try words.checkFeatures(words.featureRules["has-number"]!, on: "first", in: r)
                let caseValue = try words.checkFeatures(words.featureRules["has-case"]!, on: "first", in: r)
                precondition(number.outcome == (plural ? .fits : .insufficientInformation))
                precondition(caseValue.outcome == .insufficientInformation)
                return "dictionary=2 compatible=\(expected) selected=nil number=\(number.outcome) case=\(caseValue.outcome)"
            }
            try words.validateCoverage(of: r, in: language, wholeForms: description.wholeFormsByReadingID["I"]!)
            return "dictionary=2 selected=nil " + (try probeLegacyCalls(words, r))
        }
        precondition(log[0] == log[1])
        print("REPRO \(file.lastPathComponent) before = after \(log[0])")
    }
}
