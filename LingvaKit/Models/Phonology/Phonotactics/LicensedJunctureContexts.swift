/// Nodes represent one inventory member in one constituent-pattern slot and syllable role.
/// Traversing a word uses only permitted pairs. A node on a path from a word start to
/// a word end has a complete witness, even when reaching it requires several syllables.
struct LicensedJunctureContexts {
    private struct Arc {
        let domain: AllophonicRule.Neighbour.Domain
        let node: Int
    }

    private struct Ends {
        var allowsEmpty = false
        var first: [Int] = []
        var last: [Int] = []
    }

    private struct Node {
        let constituent: Syllable.Constituent
        let phoneme: Phoneme
        var next: [Arc] = []
        var previous: [Arc] = []
    }

    private struct ProductState: Hashable {
        let context: HardWordPhonotactics.State
        let node: Int
    }

    private let inventory: [Phoneme]
    private let phonology: Phonology
    private var ends: Set<Int> = []
    private var nodes: [Node] = []
    private var starts: Set<Int> = []
    private var viable: Set<Int> = []

    init(_ phonology: Phonology, inventory: [Phoneme]? = nil) {
        self.inventory = inventory ?? Array(phonology.phonemes.values)
        self.phonology = phonology
        let single = syllable(initial: true, final: true)
        let first = syllable(initial: true, final: false)
        let medial = syllable(initial: false, final: false)
        let last = syllable(initial: false, final: true)
        connect(first.last, medial.first, domain: .samePhonologicalWord, initial: true, final: false)
        connect(first.last, last.first, domain: .samePhonologicalWord, initial: true, final: true)
        connect(medial.last, medial.first, domain: .samePhonologicalWord, initial: false, final: false)
        connect(medial.last, last.first, domain: .samePhonologicalWord, initial: false, final: true)
        starts = Set(single.first + first.first)
        ends = Set(single.last + last.last)
        viable = reachable(from: starts, via: \.next).intersection(reachable(from: ends, via: \.previous))
        let wordRules = phonology.hardWordRules
        if !wordRules.isEmpty {
            let hard = HardWordPhonotactics(rules: wordRules, inventory: self.inventory, classes: phonology.phonemeClasses)
            if !hard.isEmpty { constrainWordPaths(with: hard) }
        }
    }

    /// Keep every legal continuation of the same prefix, with both anchors
    /// applying to that path.
    func firstUnreachableSlot(in rule: SequenceRule) -> Int? {
        let pattern = rule.pattern
        var positions = rule.atStart ? viable.intersection(starts) : viable
        return pattern.indices.first { index in
            let match = pattern[index]
            if rule.atEnd && index == pattern.count - 1 { positions.formIntersection(ends) }
            let matching = positions.filter { match.matches(nodes[$0].phoneme, classes: phonology.phonemeClasses) }
            if matching.isEmpty { return true }
            if index < pattern.count - 1 {
                positions = matching.reduce(into: Set<Int>()) { next, node in
                    nodes[node].next.forEach { arc in
                        if viable.contains(arc.node) { next.insert(arc.node) }
                    }
                }
            }
            return false
        }
    }

    /// Match the entire supplied syllable within one role. Keep its two exterior choices
    /// paired until the caller evaluates the rules, including when both choices are boundaries.
    func margins(for syllable: Syllable) -> [LicensedSyllableContexts.Margins] {
        let parts: [(Syllable.Constituent, [Phoneme.ID])] = [(.onset, syllable.onset), (.nucleus, syllable.nucleus), (.coda, syllable.coda)]
        let members = parts.flatMap { constituent, ids in ids.map { (constituent, $0) } }
        guard let (constituent, id) = members.first else { return [] }
        return viable.flatMap { start -> [LicensedSyllableContexts.Margins] in
            guard nodes[start].constituent == constituent, nodes[start].phoneme.id == id,
                  let previous = neighbours(at: start, via: \.previous, boundary: starts.contains(start), exteriorOnly: true).first else { return [] }
            let last = members.dropFirst().reduce(Set([start])) { positions, member in
                positions.reduce(into: Set<Int>()) { next, source in
                    nodes[source].next.forEach { arc in
                        let candidate = nodes[arc.node]
                        if arc.domain != .samePhonologicalWord && viable.contains(arc.node)
                            && candidate.constituent == member.0 && candidate.phoneme.id == member.1 {
                            next.insert(arc.node)
                        }
                    }
                }
            }
            return last.compactMap { end in
                neighbours(at: end, via: \.next, boundary: ends.contains(end), exteriorOnly: true).first.map {
                    .init(next: $0, previous: previous)
                }
            }
        }
    }

    func occurrences(of target: Phoneme) -> [LicensedSyllableContexts.Occurrence] {
        viable.flatMap { index -> [LicensedSyllableContexts.Occurrence] in
            let node = nodes[index]
            if node.phoneme != target { return [] }
            let previous = neighbours(at: index, via: \.previous, boundary: starts.contains(index))
            let next = neighbours(at: index, via: \.next, boundary: ends.contains(index))
            return previous.flatMap { left in
                next.map { .init(constituent: node.constituent, next: $0, previous: left) }
            }
        }
    }

    /// Look for a single licensed path supplying the structural conditions, selected
    /// neighbour and trigger. Earlier-stage writes can leave individual predicates open.
    func supports(
        _ rule: AllophonicRule.FeatureChange, on target: Phoneme,
        unresolved: (Phoneme.Match, Phoneme) -> Set<Phoneme.Test>?
    ) -> Bool {
        let structural = rule.conditions.filter { condition in
            switch condition {
            case .neighbour, .inStressedSyllable, .stress: false
            default: true
            }
        }
        let triggerNodes = rule.trigger.map { startsOfSearch($0, unresolved: unresolved) }
        return viable.contains { node in
            if nodes[node].phoneme != target { return false }
            let previous: [Arc?] = (starts.contains(node) ? [nil] : []) + nodes[node].previous.filter { viable.contains($0.node) }
            let next: [Arc?] = (ends.contains(node) ? [nil] : []) + nodes[node].next.filter { viable.contains($0.node) }
            return previous.contains { left in
                next.contains { right in
                    let before = left.map { nodes[$0.node].phoneme }
                    let after = right.map { nodes[$0.node].phoneme }
                    let position = SegmentPosition(constituent: nodes[node].constituent, nextDomain: right?.domain ?? .samePhonologicalWord,
                                                   previousDomain: left?.domain ?? .samePhonologicalWord)
                    if !position.matches(structural, previous: before, next: after, stress: .unstressed, classes: phonology.phonemeClasses) { return false }
                    if let trigger = rule.trigger, let triggerNodes {
                        guard let first = trigger.direction == .previous ? left : right, allows(first.domain, in: trigger.domain),
                              triggerNodes.contains(first.node) else { return false }
                    }
                    switch rule.operation {
                    case let .copy(_, from: selector):
                        if position.neighbour(selector, previous: before, next: after) == nil { return false }
                    case .copyFromTrigger, .set: break
                    }
                    return rule.conditions.allSatisfy { condition in
                        switch condition {
                        case let .neighbour(selector, match):
                            guard let member = position.neighbour(selector, previous: before, next: after) else { return false }
                            return unresolved(match, member) != nil
                        default: return true
                        }
                    }
                }
            }
        }
    }
}

private extension LicensedJunctureContexts {
    private func allows(_ arc: AllophonicRule.Neighbour.Domain, in domain: AllophonicRule.Neighbour.Domain) -> Bool {
        switch domain {
        case .sameOnset: arc == .sameOnset
        case .sameSyllable: arc != .samePhonologicalWord
        case .samePhonologicalWord: true
        }
    }

    private mutating func connect(
        _ left: [Int], _ right: [Int], domain: AllophonicRule.Neighbour.Domain, initial: Bool = false, final: Bool = false
    ) {
        left.forEach { source in
            right.forEach { destination in
                let kind: ForbiddenJuncture.Kind? = switch (nodes[source].constituent, nodes[destination].constituent) {
                case (.onset, .nucleus): .onsetNucleus
                case (.nucleus, .coda): .nucleusCoda
                case (.coda, .onset): .codaOnset
                default: nil
                }
                if let kind, phonology.forbids(kind, left: nodes[source].phoneme, right: nodes[destination].phoneme,
                                              initial: initial, final: final) { return }
                nodes[source].next.append(.init(domain: domain, node: destination))
                nodes[destination].previous.append(.init(domain: domain, node: source))
            }
        }
    }

    /// Intersect the slot graph with hard word constraints. Two choices can meet at a
    /// node only when their prefix leaves the same hard-rule state at that occurrence.
    private mutating func constrainWordPaths(with phonotactics: HardWordPhonotactics) {
        var known: [ProductState: Int] = [:]
        var pending: [(state: ProductState, index: Int)] = []
        var product: [Node] = []
        var productEnds: Set<Int> = []

        func index(for state: ProductState) -> Int {
            if let existing = known[state] { return existing }
            let index = product.count
            let member = nodes[state.node]
            known[state] = index
            product.append(Node(constituent: member.constituent, phoneme: member.phoneme))
            pending.append((state, index))
            return index
        }

        let productStarts = Set(starts.compactMap { start -> Int? in
            guard viable.contains(start), let state = phonotactics.advancing(phonotactics.initial, through: nodes[start].phoneme) else { return nil }
            return index(for: ProductState(context: state, node: start))
        })
        while let (state, source) = pending.popLast() {
            if ends.contains(state.node) { productEnds.insert(source) }
            nodes[state.node].next.forEach { arc in
                guard viable.contains(arc.node), let context = phonotactics.advancing(state.context, through: nodes[arc.node].phoneme) else { return }
                let destination = index(for: ProductState(context: context, node: arc.node))
                product[source].next.append(Arc(domain: arc.domain, node: destination))
                product[destination].previous.append(Arc(domain: arc.domain, node: source))
            }
        }
        nodes = product
        starts = productStarts
        ends = productEnds
        viable = reachable(from: ends, via: \.previous)
    }

    private mutating func constituent(_ constituent: Syllable.Constituent) -> Ends {
        let domain: AllophonicRule.Neighbour.Domain = constituent == .onset ? .sameOnset : .sameSyllable
        guard let patterns = phonology.syllablePatterns[constituent] else {
            // A loop licenses any nonempty length without copying all possible words.
            let slot = makeSlot(constituent, members: inventory)
            connect(slot, slot, domain: domain)
            return Ends(allowsEmpty: constituent != .nucleus, first: slot, last: slot)
        }
        var ends = Ends()
        patterns.forEach { pattern in
            if pattern.isEmpty {
                ends.allowsEmpty = true
                return
            }
            let slots = pattern.map { match in
                makeSlot(constituent, members: inventory.filter { match.matches($0, classes: phonology.phonemeClasses) })
            }
            if slots.contains(where: \.isEmpty) { return }
            ends.first += slots[0]
            ends.last += slots[slots.count - 1]
            zip(slots, slots.dropFirst()).forEach { connect($0, $1, domain: domain) }
        }
        return ends
    }

    private mutating func makeSlot(_ constituent: Syllable.Constituent, members: some Collection<Phoneme>) -> [Int] {
        let start = nodes.count
        nodes.append(contentsOf: members.map { Node(constituent: constituent, phoneme: $0) })
        return Array(start..<nodes.count)
    }

    private func neighbours(
        at index: Int, via edges: KeyPath<Node, [Arc]>, boundary: Bool, exteriorOnly: Bool = false
    ) -> [LicensedSyllableContexts.Neighbours] {
        var groups: [AllophonicRule.Neighbour.Domain: Set<Phoneme>] = [:]
        if boundary { groups[.samePhonologicalWord] = [] }
        nodes[index][keyPath: edges].forEach { arc in
            if viable.contains(arc.node) && (!exteriorOnly || arc.domain == .samePhonologicalWord) {
                groups[arc.domain, default: []].insert(nodes[arc.node].phoneme)
            }
        }
        return groups.map { domain, phonemes in
            .init(domain: domain, phonemes: phonemes, wordEdge: boundary && domain == .samePhonologicalWord)
        }
    }

    private func reachable(from seeds: Set<Int>, via edges: KeyPath<Node, [Arc]>) -> Set<Int> {
        var seen = seeds
        var frontier = seeds
        while !frontier.isEmpty {
            frontier = frontier.reduce(into: Set<Int>()) { next, node in
                nodes[node][keyPath: edges].forEach { arc in
                    if seen.insert(arc.node).inserted { next.insert(arc.node) }
                }
            }
        }
        return seen
    }

    /// Starting at eligible donors, walk backwards through transparent, unblocked
    /// occurrences. Each collected node can be the first candidate examined by a search.
    private func startsOfSearch(
        _ search: SegmentSearch, unresolved: (Phoneme.Match, Phoneme) -> Set<Phoneme.Test>?
    ) -> Set<Int> {
        func admits(_ match: Phoneme.Match, on member: Phoneme) -> Bool {
            guard let required = unresolved(match, member) else { return false }
            return !search.blockers.contains { unresolved($0, member)?.isSubset(of: required) == true }
        }
        let eligible = Set(phonology.phonemes.values.filter { admits(search.eligible, on: $0) })
        let transparent = Set(phonology.phonemes.values.filter { member in
            search.transparent.contains { admits($0, on: member) }
        })
        let reverse: KeyPath<Node, [Arc]> = search.direction == .next ? \.previous : \.next
        var reached = viable.filter { eligible.contains(nodes[$0].phoneme) }
        var frontier = reached
        while !frontier.isEmpty {
            frontier = frontier.reduce(into: Set<Int>()) { next, node in
                nodes[node][keyPath: reverse].forEach { arc in
                    if allows(arc.domain, in: search.domain) && viable.contains(arc.node)
                        && transparent.contains(nodes[arc.node].phoneme) && reached.insert(arc.node).inserted {
                        next.insert(arc.node)
                    }
                }
            }
        }
        return reached
    }

    private mutating func syllable(initial: Bool, final: Bool) -> Ends {
        let onset = constituent(.onset)
        let nucleus = constituent(.nucleus)
        let coda = constituent(.coda)
        connect(onset.last, nucleus.first, domain: .sameSyllable, initial: initial, final: final)
        connect(nucleus.last, coda.first, domain: .sameSyllable, initial: initial, final: final)
        return Ends(first: onset.first + (onset.allowsEmpty ? nucleus.first : []),
                    last: coda.last + (coda.allowsEmpty ? nucleus.last : []))
    }
}
