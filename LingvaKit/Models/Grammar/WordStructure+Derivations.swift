public extension WordStructure {
    /// An authored link from one entry to a separate entry in the same variety.
    struct Derivation: Equatable, Sendable {
        public let baseEntryID: String
        public let derivedEntryID: String

        public init(baseEntryID: String, derivedEntryID: String) {
            self.baseEntryID = baseEntryID
            self.derivedEntryID = derivedEntryID
        }
    }

    /// The authored links in derived-entry ID order.
    var derivations: [Derivation] { derivationIndex.links }

    /// Returns the recorded direct base of a known entry, when present.
    func directBase(of entryID: String) throws -> WordEntry? {
        if let position = derivationIndex.basePositions[entryID] { return entries[position] }
        try validateDerivationEntry(entryID)
        return nil
    }

    /// Returns only the known entry's direct derivatives, in entry ID order.
    func directDerivatives(of entryID: String) throws -> [WordEntry] {
        if let positions = derivationIndex.derivedPositions[entryID] { return positions.map { entries[$0] } }
        try validateDerivationEntry(entryID)
        return []
    }
}

extension WordStructure {
    struct DerivationIndex: Equatable, Sendable {
        static let empty = Self(basePositions: [:], derivedPositions: [:], links: [])

        let basePositions: [String: Int]
        let derivedPositions: [String: [Int]]
        let links: [Derivation]
    }
}

extension WordStructure.DerivationIndex {
    static func validated(_ links: [WordStructure.Derivation], entries: [WordEntry]) throws -> Self {
        if links.isEmpty { return .empty }
        let positions = Dictionary(uniqueKeysWithValues: entries.indices.map { (entries[$0].id, $0) })
        var bases: [String: Int] = [:]
        var derivatives: [String: [Int]] = [:]
        var parents = Array(entries.indices)
        var sizes = Array(repeating: 1, count: entries.count)

        func representative(of index: Int) -> Int {
            var position = index
            while position != parents[position] {
                parents[position] = parents[parents[position]]
                position = parents[position]
            }
            return position
        }

        try links.enumerated().forEach { index, link in
            let path = ["derivations", String(index)]
            guard let base = positions[link.baseEntryID] else {
                throw Grammar.ValidationError(path: path + ["baseEntryID"], reason: "unknown base entry `\(link.baseEntryID)`")
            }
            guard let derived = positions[link.derivedEntryID] else {
                throw Grammar.ValidationError(path: path + ["derivedEntryID"], reason: "unknown derived entry `\(link.derivedEntryID)`")
            }
            if base == derived {
                throw Grammar.ValidationError(path: path + ["derivedEntryID"], reason: "an entry cannot derive from itself")
            }
            if let previous = bases[link.derivedEntryID] {
                if previous == base {
                    throw Grammar.ValidationError(path: path + ["derivedEntryID"], reason: "duplicate derivation link")
                }
                throw Grammar.ValidationError(path: path + ["baseEntryID"], reason: "the derived entry already has a direct base")
            }

            let baseRoot = representative(of: base)
            let derivedRoot = representative(of: derived)
            // With no base of its own yet, the derived entry is the root of its derivation tree.
            if baseRoot == derivedRoot {
                throw Grammar.ValidationError(path: path + ["baseEntryID"], reason: "the derivation link closes a cycle")
            }
            let (parent, child) = sizes[baseRoot] >= sizes[derivedRoot] ? (baseRoot, derivedRoot) : (derivedRoot, baseRoot)
            parents[child] = parent
            sizes[parent] += sizes[child]
            bases[link.derivedEntryID] = base
            derivatives[link.baseEntryID, default: []].append(derived)
        }
        return Self(
            basePositions: bases,
            derivedPositions: derivatives.mapValues { $0.sorted { entries[$0].id < entries[$1].id } },
            links: links.sorted { $0.derivedEntryID < $1.derivedEntryID }
        )
    }
}

private extension WordStructure {
    func validateDerivationEntry(_ entryID: String) throws {
        if !entries.contains(where: { $0.id == entryID }) {
            throw Grammar.ValidationError(path: ["entryID"], reason: "unknown entry `\(entryID)`")
        }
    }
}
