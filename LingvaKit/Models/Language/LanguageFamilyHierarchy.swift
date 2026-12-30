/// A validated hierarchy over a language configuration's family labels.
public struct LanguageFamilyHierarchy {
    public struct Family: Equatable, Identifiable, Sendable {
        public let id: String
        public let name: String
        /// Direct parent IDs in authoring order.
        public let parentIDs: [String]

        public init(id: String, name: String, parentIDs: [String] = []) {
            self.id = id
            self.name = name
            self.parentIDs = parentIDs
        }
    }

    /// Associates an existing flat family label with a stable family ID.
    public struct LegacyGroup: Equatable, Sendable {
        public let familyID: String
        public let familyName: String

        public init(familyName: String, familyID: String) {
            self.familyID = familyID
            self.familyName = familyName
        }
    }

    public struct ValidationError: Equatable, Error, Sendable {
        public let path: [String]
        public let reason: String

        public init(path: [String], reason: String) {
            self.path = path
            self.reason = reason
        }
    }

    struct Storage {
        let legacyGroups: [LegacyGroup]
        fileprivate(set) var records: [Family]

        fileprivate let directEntryIndices: [[Int]]
        fileprivate let graph: FamilyHierarchyGraph

        init(configuration: LanguageConfiguration, families: [Family], legacyGroups: [LegacyGroup]) throws {
            let graph = try FamilyHierarchyGraph(families)
            let familyByLabel = try LanguageFamilyHierarchy.indexLegacyGroups(legacyGroups, indices: graph.indices)
            self.legacyGroups = legacyGroups
            self.records = families
            self.directEntryIndices = try LanguageFamilyHierarchy.linkedMembers(
                in: configuration, familyByLabel: familyByLabel, familyCount: families.count
            )
            self.graph = graph
        }
    }

    /// The entries and any explicitly attached configuration metadata.
    public let configuration: LanguageConfiguration

    private let storage: Storage

    public init(configuration: LanguageConfiguration, families: [Family], legacyGroups: [LegacyGroup]) throws {
        let storage = try Storage(configuration: configuration, families: families, legacyGroups: legacyGroups)
        self.init(configuration: configuration.familyHierarchyStorage == nil ? configuration : configuration.retainingFamilyHierarchy(storage),
                  storage: storage)
    }

    init(configuration: LanguageConfiguration, storage: Storage) {
        self.configuration = configuration
        self.storage = storage
    }
}

public extension LanguageFamilyHierarchy {
    /// Returns each reachable ancestor once, in stable ID order.
    func ancestors(of familyID: String) -> [Family]? {
        graph.indices[familyID].map { index in
            sortedFamilies(graph.reachable(from: index, along: graph.parents))
        }
    }

    /// Returns each reachable descendant once, in stable ID order.
    func descendants(of familyID: String) -> [Family]? {
        graph.indices[familyID].map { index in
            sortedFamilies(graph.reachable(from: index, along: graph.children))
        }
    }

    /// Returns the original entries linked directly to this family, in configuration order.
    func directMembers(of familyID: String) -> [LanguageConfiguration.Entry]? {
        graph.indices[familyID].map { directEntryIndices[$0].map { configuration.entries[$0] } }
    }

    /// The authored families in stable ID order.
    var families: [Family] {
        graph.sortedIndices.map { records[$0] }
    }

    func family(id: String) -> Family? {
        graph.indices[id].map { records[$0] }
    }

    /// The authored associations between flat labels and stable family IDs.
    var legacyGroups: [LegacyGroup] { storage.legacyGroups }

    /// Returns direct and inherited members once each, in configuration order.
    func members(of familyID: String) -> [LanguageConfiguration.Entry]? {
        graph.indices[familyID].map { index in
            let descendants = graph.reachable(from: index, along: graph.children)
            return descendants.union([index]).flatMap { directEntryIndices[$0] }.sorted().map { configuration.entries[$0] }
        }
    }

    /// Makes a copy with the family's new display name.
    func renamingFamily(_ familyID: String, to name: String) throws -> Self {
        guard let index = graph.indices[familyID] else {
            throw ValidationError(path: ["familyID"], reason: "unknown family `\(familyID)`")
        }
        let family = records[index]
        var revised = storage
        revised.records[index] = .init(id: family.id, name: name, parentIDs: family.parentIDs)
        let updated = configuration.familyHierarchyStorage == nil ? configuration : configuration.retainingFamilyHierarchy(revised)
        return Self(configuration: updated, storage: revised)
    }

    /// Retains the selected varieties in source order and all of their family ancestry.
    func selectingVarieties(_ languageIDs: [Language.ID]) throws -> Self {
        let knownIDs = Set(configuration.entries.map(\.language.id))
        let selected = try languageIDs.enumerated().reduce(into: Set<Language.ID>()) { selected, row in
            let field = ["languageIDs", String(row.offset)]
            if !knownIDs.contains(row.element) {
                throw ValidationError(path: field, reason: "unknown variety `\(row.element)`")
            }
            if !selected.insert(row.element).inserted {
                throw ValidationError(path: field, reason: "duplicate selected variety `\(row.element)`")
            }
        }
        let entries = configuration.entries.filter { selected.contains($0.language.id) }
        let split = try LanguageConfiguration(entries: entries)
        let labels = Set(entries.map(\.familyName))
        let groups = legacyGroups.filter { labels.contains($0.familyName) }
        let direct = Set(groups.compactMap { graph.indices[$0.familyID] })
        let families = sortedFamilies(graph.reachable(including: direct, along: graph.parents))
        let selection = try Self(configuration: split, families: families, legacyGroups: groups)
        return configuration.familyHierarchyStorage == nil ? selection : selection.persisting()
    }
}

extension LanguageFamilyHierarchy {
    func persisting() -> Self {
        Self(configuration: configuration.retainingFamilyHierarchy(storage), storage: storage)
    }
}

private extension LanguageFamilyHierarchy {
    static func indexLegacyGroups(_ groups: [LegacyGroup], indices: [String: Int]) throws -> [String: Int] {
        try groups.enumerated().reduce(into: [:]) { index, row in
            let path = ["legacyGroups", String(row.offset)]
            let label = row.element.familyName
            if label.isEmpty {
                throw ValidationError(path: path + ["familyName"], reason: "empty legacy family label")
            }
            if index[label] != nil {
                throw ValidationError(path: path + ["familyName"], reason: "duplicate legacy family label `\(label)`")
            }
            guard let family = indices[row.element.familyID] else {
                throw ValidationError(path: path + ["familyID"], reason: "unknown family `\(row.element.familyID)`")
            }
            index[label] = family
        }
    }

    static func linkedMembers(
        in configuration: LanguageConfiguration, familyByLabel: [String: Int], familyCount: Int
    ) throws -> [[Int]] {
        let entryIndexByID = Dictionary(uniqueKeysWithValues: configuration.entries.enumerated().map { ($0.element.language.id, $0.offset) })
        let members = try configuration.families.reduce(into: Array(repeating: [Int](), count: familyCount)) { result, group in
            let entryIndices = group.members.compactMap { entryIndexByID[$0.id] }
            guard let family = familyByLabel[group.id] else {
                let path = entryIndices.first.map { ["entries", String($0), "familyName"] } ?? ["legacyGroups"]
                throw ValidationError(path: path, reason: "no family ID associated with legacy label `\(group.id)`")
            }
            result[family].append(contentsOf: entryIndices)
        }
        return members.map { $0.sorted() }
    }

    var directEntryIndices: [[Int]] { storage.directEntryIndices }

    var graph: FamilyHierarchyGraph { storage.graph }

    var records: [Family] { storage.records }

    func sortedFamilies(_ indices: Set<Int>) -> [Family] {
        indices.map { records[$0] }.sorted { $0.id < $1.id }
    }
}

fileprivate struct FamilyHierarchyGraph {
    struct Frame {
        let family: Int
        var nextParent = 0
    }

    enum Visit {
        case active
        case complete
    }

    let children: [[Int]]
    let indices: [String: Int]
    let parents: [[Int]]
    let sortedIndices: [Int]

    init(_ families: [LanguageFamilyHierarchy.Family]) throws {
        let indices = try Self.indexFamilies(families)
        let parents = try Self.indexParents(families, indices: indices)
        try Self.validateAcyclic(parents)
        self.children = parents.enumerated().reduce(into: Array(repeating: [Int](), count: families.count)) { result, row in
            row.element.forEach { result[$0].append(row.offset) }
        }
        self.indices = indices
        self.parents = parents
        self.sortedIndices = families.indices.sorted { families[$0].id < families[$1].id }
    }

    func reachable(from root: Int, along edges: [[Int]]) -> Set<Int> {
        var seen = reachable(including: [root], along: edges)
        seen.remove(root)
        return seen
    }

    func reachable(including roots: Set<Int>, along edges: [[Int]]) -> Set<Int> {
        var seen = roots
        var pending = Array(roots)
        while let index = pending.popLast() {
            edges[index].forEach { next in
                if seen.insert(next).inserted { pending.append(next) }
            }
        }
        return seen
    }
}

private extension FamilyHierarchyGraph {
    typealias ValidationError = LanguageFamilyHierarchy.ValidationError

    static func indexFamilies(_ families: [LanguageFamilyHierarchy.Family]) throws -> [String: Int] {
        try families.enumerated().reduce(into: [:]) { indices, row in
            let path = ["families", String(row.offset), "id"]
            let id = row.element.id
            if id.isEmpty { throw ValidationError(path: path, reason: "empty family ID") }
            if indices.updateValue(row.offset, forKey: id) != nil {
                throw ValidationError(path: path, reason: "duplicate family ID `\(id)`")
            }
        }
    }

    static func indexParents(_ families: [LanguageFamilyHierarchy.Family], indices: [String: Int]) throws -> [[Int]] {
        try families.enumerated().map { index, family in
            var seen: Set<Int> = []
            return try family.parentIDs.enumerated().map { offset, parentID in
                let field = ["families", String(index), "parentIDs", String(offset)]
                guard let parent = indices[parentID] else {
                    throw ValidationError(path: field, reason: "unknown parent family `\(parentID)`")
                }
                if parent == index {
                    throw ValidationError(path: field, reason: "family cannot be its own parent")
                }
                if !seen.insert(parent).inserted {
                    throw ValidationError(path: field, reason: "duplicate parent family `\(parentID)`")
                }
                return parent
            }
        }
    }

    static func validateAcyclic(_ parents: [[Int]]) throws {
        var visits = Array<Visit?>(repeating: nil, count: parents.count)
        try parents.indices.forEach { start in
            if visits[start] != nil { return }
            visits[start] = .active
            var pending = [Frame(family: start)]
            while let frame = pending.last {
                if frame.nextParent == parents[frame.family].count {
                    visits[frame.family] = .complete
                    pending.removeLast()
                    continue
                }
                let parent = parents[frame.family][frame.nextParent]
                pending[pending.count - 1].nextParent += 1
                switch visits[parent] {
                case .active:
                    let field = ["families", String(frame.family), "parentIDs", String(frame.nextParent)]
                    throw ValidationError(path: field, reason: "parent link closes a family cycle")
                case .complete:
                    break
                case nil:
                    visits[parent] = .active
                    pending.append(Frame(family: parent))
                }
            }
        }
    }
}
