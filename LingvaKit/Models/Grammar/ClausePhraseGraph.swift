/// The direct edges of a validated phrase graph. Reachability uses those edges on demand.
struct ClausePhraseGraph {
    private let overtPhrases: Set<Int>
    private let phraseIndices: [String: Int]
    private let phraseParents: [[Int]]
    private let wordParents: [String: [Int]]

    init(phrases: [ClauseReading.Phrase], indices: [String: Int], wordIDs: Set<String>, overtWords: Set<String>) throws {
        var phraseParents = Array(repeating: [Int](), count: phrases.count)
        var wordParents: [String: [Int]] = [:]
        try phrases.enumerated().forEach { index, phrase in
            var direct: Set<ClauseReading.Member> = []
            try phrase.members.enumerated().forEach { memberIndex, member in
                let path = ["phrases", String(index), "members", String(memberIndex)]
                if !direct.insert(member).inserted {
                    throw Grammar.ValidationError(path: path, reason: "duplicate phrase member")
                }
                switch member {
                case let .word(id):
                    if !wordIDs.contains(id) { throw Grammar.ValidationError(path: path, reason: "unknown word") }
                    wordParents[id, default: []].append(index)
                case let .phrase(id):
                    guard let child = indices[id] else { throw Grammar.ValidationError(path: path, reason: "unknown phrase") }
                    phraseParents[child].append(index)
                }
            }
        }
        try Self.validateAcyclic(phrases, indices: indices)
        try Self.validateHeads(phrases, phraseParents: phraseParents, wordParents: wordParents)
        self.overtPhrases = Self.ancestors(of: overtWords.flatMap { wordParents[$0, default: []] }, in: phraseParents)
        self.phraseIndices = indices
        self.phraseParents = phraseParents
        self.wordParents = wordParents
    }
}

extension ClausePhraseGraph {
    func contains(_ member: ClauseReading.Member, in phraseID: String) -> Bool {
        guard let index = phraseIndices[phraseID] else { return false }
        let parents: [Int]
        switch member {
        case let .word(id): parents = wordParents[id, default: []]
        case let .phrase(id): parents = phraseIndices[id].map { phraseParents[$0] } ?? []
        }
        return Self.ancestors(of: parents, in: phraseParents, stoppingAt: index).contains(index)
    }

    func hasOvertWords(_ phraseID: String) -> Bool {
        phraseIndices[phraseID].map { overtPhrases.contains($0) } ?? false
    }

    func hasPhrase(_ id: String) -> Bool {
        phraseIndices[id] != nil
    }
}

private extension ClausePhraseGraph {
    enum Visit {
        case active
        case finished
        case unseen
    }

    static func ancestors(of seeds: [Int], in parents: [[Int]], stoppingAt target: Int? = nil) -> Set<Int> {
        var seen = Set(seeds)
        var stack = Array(seen)
        while let node = stack.popLast() {
            if node == target { break }
            parents[node].forEach { parent in
                if seen.insert(parent).inserted { stack.append(parent) }
            }
        }
        return seen
    }

    static func validateAcyclic(_ phrases: [ClauseReading.Phrase], indices: [String: Int]) throws {
        var visits = Array(repeating: Visit.unseen, count: phrases.count)
        try phrases.indices.forEach { root in
            guard visits[root] == .unseen else { return }
            var stack = [(index: root, next: 0)]
            visits[root] = .active
            while let frame = stack.popLast() {
                let members = phrases[frame.index].members
                if frame.next == members.count {
                    visits[frame.index] = .finished
                    continue
                }
                stack.append((frame.index, frame.next + 1))
                switch members[frame.next] {
                case let .phrase(id):
                    guard let child = indices[id] else { continue }
                    switch visits[child] {
                    case .active:
                        throw Grammar.ValidationError(path: ["phrases", String(frame.index), "members", String(frame.next)],
                                                      reason: "cyclic phrase membership")
                    case .unseen:
                        visits[child] = .active
                        stack.append((child, 0))
                    case .finished: break
                    }
                case .word: break
                }
            }
        }
    }

    static func validateHeads(_ phrases: [ClauseReading.Phrase], phraseParents: [[Int]], wordParents: [String: [Int]]) throws {
        // Check shared heads together, keeping only one head's ancestor set at a time.
        let heads = phrases.indices.reduce(into: [String: [Int]]()) { result, index in
            if let head = phrases[index].headWordID { result[head, default: []].append(index) }
        }
        let invalid = heads.compactMap { head, indices in
            let direct = wordParents[head, default: []]
            if indices.count == 1, let index = indices.first, direct.contains(index) { return nil as Int? }
            let ancestors = ancestors(of: direct, in: phraseParents)
            return indices.first { !ancestors.contains($0) }
        }.min()
        if let invalid {
            throw Grammar.ValidationError(path: ["phrases", String(invalid), "headWordID"], reason: "head is outside the phrase")
        }
    }
}
