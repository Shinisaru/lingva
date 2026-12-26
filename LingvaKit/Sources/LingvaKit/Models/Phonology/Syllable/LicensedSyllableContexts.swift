/// The inventory members that can fill each slot of a viable constituent alternative.
/// Neighbour choices remain paired with their target slot until coverage is checked.
struct LicensedSyllableContexts {
    struct Margins {
        let next: Neighbours
        let previous: Neighbours
    }

    struct Neighbours {
        let domain: AllophonicRule.Neighbour.Domain
        let phonemes: Set<Phoneme>
        let wordEdge: Bool

        init(domain: AllophonicRule.Neighbour.Domain, phonemes: Set<Phoneme>, wordEdge: Bool = false) {
            self.domain = domain
            self.phonemes = phonemes
            self.wordEdge = wordEdge
        }
    }

    struct Occurrence {
        let constituent: Syllable.Constituent
        let next: Neighbours
        let previous: Neighbours
    }

    private struct ConstituentPatterns {
        let allowsEmpty: Bool
        let alternatives: [[Set<Phoneme>]]
        let first: Set<Phoneme>
        let last: Set<Phoneme>

        init(alternatives: [[Set<Phoneme>]]) {
            self.alternatives = alternatives
            allowsEmpty = alternatives.contains(where: \.isEmpty)
            first = alternatives.compactMap(\.first).reduce(into: []) { $0.formUnion($1) }
            last = alternatives.compactMap(\.last).reduce(into: []) { $0.formUnion($1) }
        }
    }

    let first: Set<Phoneme>
    let last: Set<Phoneme>
    private let coda: ConstituentPatterns
    private let nucleus: ConstituentPatterns
    private let onset: ConstituentPatterns

    init(_ phonology: Phonology) {
        let inventory = Set(phonology.phonemes.values)
        var slots: [Phoneme.Match: Set<Phoneme>] = [:]
        func patterns(for constituent: Syllable.Constituent) -> ConstituentPatterns {
            guard let declared = phonology.syllablePatterns[constituent] else {
                // Three slots suffice to witness every immediate-neighbour context of
                // an unconstrained constituent, including a target between two members.
                let minimum = constituent == .nucleus ? 1 : 0
                return ConstituentPatterns(alternatives: (minimum...3).map { Array(repeating: inventory, count: $0) })
            }
            let alternatives = declared.compactMap { pattern -> [Set<Phoneme>]? in
                let members = pattern.map { match in
                    if let known = slots[match] { return known }
                    let matched = inventory.filter { match.matches($0, classes: phonology.phonemeClasses) }
                    slots[match] = matched
                    return matched
                }
                return members.contains(where: \.isEmpty) ? nil : members
            }
            return ConstituentPatterns(alternatives: alternatives)
        }
        coda = patterns(for: .coda)
        nucleus = patterns(for: .nucleus)
        onset = patterns(for: .onset)
        if coda.alternatives.isEmpty || nucleus.alternatives.isEmpty || onset.alternatives.isEmpty {
            first = []
            last = []
        } else {
            first = onset.allowsEmpty ? onset.first.union(nucleus.first) : onset.first
            last = coda.allowsEmpty ? coda.last.union(nucleus.last) : coda.last
        }
    }

    func occurrences(of target: Phoneme) -> [Occurrence] {
        if first.isEmpty { return [] }
        let precedingSyllable = Neighbours(domain: .samePhonologicalWord, phonemes: last, wordEdge: true)
        let followingSyllable = Neighbours(domain: .samePhonologicalWord, phonemes: first, wordEdge: true)

        func occurrences(
            in constituent: Syllable.Constituent, patterns: ConstituentPatterns,
            before: [Neighbours], after: [Neighbours]
        ) -> [Occurrence] {
            let domain: AllophonicRule.Neighbour.Domain = constituent == .onset ? .sameOnset : .sameSyllable
            return patterns.alternatives.flatMap { slots in
                slots.indices.filter { slots[$0].contains(target) }.flatMap { index in
                    let previous = index == 0 ? before : [Neighbours(domain: domain, phonemes: slots[index - 1])]
                    let next = index + 1 == slots.count ? after : [Neighbours(domain: domain, phonemes: slots[index + 1])]
                    return previous.flatMap { left in
                        next.map { right in Occurrence(constituent: constituent, next: right, previous: left) }
                    }
                }
            }
        }

        func sameSyllable(_ members: Set<Phoneme>) -> [Neighbours] {
            members.isEmpty ? [] : [Neighbours(domain: .sameSyllable, phonemes: members)]
        }
        let beforeNucleus = sameSyllable(onset.last) + (onset.allowsEmpty ? [precedingSyllable] : [])
        let afterNucleus = sameSyllable(coda.first) + (coda.allowsEmpty ? [followingSyllable] : [])
        return occurrences(in: .onset, patterns: onset, before: [precedingSyllable], after: sameSyllable(nucleus.first))
            + occurrences(in: .nucleus, patterns: nucleus, before: beforeNucleus, after: afterNucleus)
            + occurrences(in: .coda, patterns: coda, before: sameSyllable(nucleus.last), after: [followingSyllable])
    }
}

extension LicensedSyllableContexts.Neighbours {
    func choices(
        for tests: Set<AllophonicRule.NeighbourMatch>, copying reads: Set<ExternalDonorRead> = [],
        classes: [PhonemeClass.ID: PhonemeClass]
    ) -> [Phoneme?] {
        let members = phonemes.representatives(for: tests, copying: reads, classes: classes)
        return wordEdge ? [nil] + members : members
    }
}
