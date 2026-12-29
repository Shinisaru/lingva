/// Scope and order evidence from a clause reading that has already passed public validation.
struct ConstructionReadingIndex {
    struct Contribution {
        var bounds: ClosedRange<Int>?
        var hasOvertWord: Bool = false
        var unresolved: Bool = false
    }

    let phrases: [String: ClauseReading.Phrase]
    let words: [String: PreparedGrammaticalReading.Word]
    private let phraseContributions: [String: Contribution]
    private let wordContributions: [String: Contribution]

    init(_ reading: ClauseReading) {
        let phrases = Dictionary(uniqueKeysWithValues: reading.phrases.map { ($0.id, $0) })
        let words = Dictionary(uniqueKeysWithValues: reading.grammarReading.words.map { ($0.id, $0) })
        let positions = Dictionary(uniqueKeysWithValues: (reading.wordOrder ?? []).enumerated().map { ($0.element, $0.offset) })
        let overtWords = Set(reading.grammarReading.morphemes.map(\.grammaticalWordID))
        let wordContributions = overtWords.reduce(into: [String: Contribution]()) { result, id in
            let position = positions[id]
            result[id] = .init(bounds: position.map { $0...$0 }, hasOvertWord: true, unresolved: position == nil)
        }
        self.phrases = phrases
        self.words = words
        self.phraseContributions = Self.collectPhraseContributions(reading.phrases, words: wordContributions)
        self.wordContributions = wordContributions
    }
}

extension ConstructionReadingIndex {
    func contribution(of member: ClauseReading.Member) -> Contribution {
        switch member {
        case let .phrase(id): phraseContributions[id, default: .init()]
        case let .word(id): wordContributions[id, default: .init()]
        }
    }

    func descendants(of phraseID: String) -> Set<ClauseReading.Member> {
        var seen: Set<ClauseReading.Member> = []
        var pending = phrases[phraseID]?.members ?? []
        while let member = pending.popLast() {
            guard seen.insert(member).inserted else { continue }
            switch member {
            case let .phrase(id): pending.append(contentsOf: phrases[id]?.members ?? [])
            case .word: break
            }
        }
        return seen
    }

    func hasMember(_ member: ClauseReading.Member) -> Bool {
        switch member {
        case let .phrase(id): phrases[id] != nil
        case let .word(id): words[id] != nil
        }
    }
}

extension ConstructionReadingIndex.Contribution {
    mutating func include(_ other: Self) {
        if let incoming = other.bounds {
            bounds = bounds.map { min($0.lowerBound, incoming.lowerBound)...max($0.upperBound, incoming.upperBound) } ?? incoming
        }
        hasOvertWord = hasOvertWord || other.hasOvertWord
        unresolved = unresolved || other.unresolved
    }
}

private extension ConstructionReadingIndex {
    static func collectPhraseContributions(
        _ phrases: [ClauseReading.Phrase], words: [String: Contribution]
    ) -> [String: Contribution] {
        var parents: [String: [String]] = [:]
        var pending: [String: Int] = [:]
        var contributions = phrases.reduce(into: [String: Contribution]()) { result, phrase in
            result[phrase.id] = phrase.members.reduce(into: Contribution()) { evidence, member in
                switch member {
                case let .word(id): evidence.include(words[id, default: .init()])
                case let .phrase(id):
                    parents[id, default: []].append(phrase.id)
                    pending[phrase.id, default: 0] += 1
                }
            }
        }
        var ready = phrases.map(\.id).filter { pending[$0, default: 0] == 0 }
        while let phrase = ready.popLast() {
            let evidence = contributions[phrase, default: .init()]
            parents[phrase, default: []].forEach { parent in
                contributions[parent, default: .init()].include(evidence)
                pending[parent, default: 0] -= 1
                if pending[parent] == 0 { ready.append(parent) }
            }
        }
        return contributions
    }
}
