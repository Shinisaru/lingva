import LingvaKit

@main
struct RegisterPolitenessExample {
    static func main() throws {
        try showGermanAddress()
        try showJapaneseMarking()
    }

    private static func makeClauses(languageID: String, entries: [WordEntry], categories: [String: Set<String>] = [:]) throws -> ClauseStructure {
        let grammar = try Grammar(languageID: languageID, categories: categories, morphemes: [.init(id: "unit")])
        return try ClauseStructure(words: .init(grammar: grammar, entries: entries), relationIDs: ["subject"], roleIDs: ["eater"])
    }

    private static func makeReading(
        languageID: String, words: [PreparedGrammaticalReading.Word],
        predicateID: String, subjectID: String, participants: [ClauseReading.Participant]
    ) throws -> ClauseReading {
        let order = words.map(\.id)
        let phrase = try PhonologicalPhrase(id: "phrase", forms: order, boundaries: order.dropFirst().map { _ in .word })
        let prepared = PreparedGrammaticalReading(
            id: "reading", languageID: languageID, phrase: phrase, words: words, morphemes: order.enumerated().map { index, id in
                .init(id: "use-\(id)", morphemeID: "unit", grammaticalWordID: id, spans: [.init(wordIndex: index, segments: 0..<1)])
            }
        )
        let subject = ClauseReading.Argument(id: "subject", relationID: "subject", realization: .overt(.word(subjectID)))
        let events: [ClauseReading.Event] = languageID == "ja"
            ? [.init(id: "eating", clauseID: "clause", roles: [.init(roleID: "eater", participantID: "eater", argumentID: subject.id)])]
            : []
        return .init(grammarReading: prepared, clauses: [.init(id: "clause", predicateWordID: predicateID, arguments: [subject])],
                     events: events, participants: participants, wordOrder: order)
    }

    private static func showGermanAddress() throws {
        let entry = WordEntry(id: "address", senses: [], forms: ["du", "ihr", "Sie"].map { .init(id: $0) })
        let clauses = try makeClauses(languageID: "de", entries: [entry], categories: ["number": ["plural"]])
        let rows: [(String, String, String?)] = [("du", "familiar", "one"), ("ihr", "familiar", "several"), ("Sie", "polite", nil)]
        try rows.forEach { form, style, requiredCount in
            let address = PreparedGrammaticalReading.Word.withLexicalReference(
                id: "address", reference: .init(entryID: entry.id, formID: form)
            )
            let verb = form == "Sie"
                ? PreparedGrammaticalReading.Word.withFeatures(id: "verb", features: ["number": .init(value: .specified("plural"))])
                : .init(id: "verb")
            let reading = try makeReading(languageID: "de", words: [address, verb], predicateID: verb.id,
                                          subjectID: address.id, participants: [.init(id: "audience")])
            let count = requiredCount.map { UsageCondition.Requirement(.addresseeCount, allowedValues: [$0]) }
            let condition = UsageCondition(languageID: "de", entryID: entry.id, formID: form, requirements: [
                .init(.politeness(.addressee), allowedValues: [style])
            ] + [count].compactMap { $0 })
            try (["one", "several", nil] as [String?]).forEach { supplied in
                let context = UsageContext(addresseeCount: supplied, participants: [.addressee: "audience"],
                                           politeness: [.addressee: style])
                let result = try clauses.checkUsage(condition, for: address.id, context: context, in: reading)
                let expected: UsageCheck.Outcome
                if let requiredCount {
                    expected = supplied.map { $0 == requiredCount ? .fits : .conflicts } ?? .insufficientInformation
                } else {
                    expected = .fits
                }
                precondition(result.outcome == expected && result.context.addresseeCount == supplied)
                print("\(form), addressee count \(supplied ?? "unknown"): \(result.outcome).")
            }
        }
    }

    private static func showJapaneseMarking() throws {
        let rows: [(String, String, [UsageCondition.Requirement])] = [
            ("eat", "食べる", []),
            ("eat", "食べます", [.init(.politeness(.addressee), allowedValues: ["polite"])]),
            ("eat-honorific", "召し上がる", [.init(.politeness(.referent), allowedValues: ["honorific"])]),
            ("eat-honorific", "召し上がります", [
                .init(.politeness(.addressee), allowedValues: ["polite"]),
                .init(.politeness(.referent), allowedValues: ["honorific"])
            ])
        ]
        let entries = ["eat", "eat-honorific"].map { entryID in
            WordEntry(id: entryID, senses: [.init(id: "eat", gloss: "eat")],
                      forms: rows.filter { $0.0 == entryID }.map { .init(id: $0.1) })
        }
        let clauses = try makeClauses(languageID: "ja", entries: entries)
        let participants: [ClauseReading.Participant] = [.init(id: "speaker"), .init(id: "listener"), .init(id: "eater")]
        let context = UsageContext(
            participants: [.speaker: "speaker", .addressee: "listener", .referent: "eater"],
            politeness: [.addressee: "polite", .referent: "honorific"]
        )
        try rows.forEach { entryID, form, markings in
            let verb = PreparedGrammaticalReading.Word.withLexicalReference(
                id: "verb", reference: .init(entryID: entryID, formID: form, senseID: "eat")
            )
            let reading = try makeReading(languageID: "ja", words: [.init(id: "subject"), verb], predicateID: verb.id,
                                          subjectID: "subject", participants: participants)
            let condition = UsageCondition(languageID: "ja", entryID: entryID, formID: form, requirements: markings)
            let result = try clauses.checkUsage(condition, for: verb.id, context: context, in: reading)
            let targets = result.requirementChecks.compactMap { check -> String? in
                switch check.requirement.dimension {
                case let .politeness(role): result.participants[role]?.id
                case .register, .addresseeCount: nil
                }
            }
            precondition(result.sense?.id == "eat")
            precondition(result.outcome == (markings.isEmpty ? .unconstrained : .fits))
            precondition(targets.count == markings.count)
            print("\(form) ‘eat’, positively marked targets: \(targets.isEmpty ? "none supplied" : targets.joined(separator: ", ")).")
        }
    }
}
