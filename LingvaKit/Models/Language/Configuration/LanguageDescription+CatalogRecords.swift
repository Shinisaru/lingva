struct DescriptionCatalogUsageRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case builtInRevision, extensions, selections
    }

    private let builtInRevision: Int
    private let extensions: [StrictConfigurationRecord<CatalogExtensionRecord>]
    private let selections: [StrictConfigurationRecord<CatalogCategorySelectionRecord>]

    init(_ usage: Grammar.CatalogUsage) {
        builtInRevision = 1
        extensions = Self.extensionRecords(in: usage.catalog).map(StrictConfigurationRecord.init)
        selections = usage.selections.values.sorted { $0.localID < $1.localID }.map {
            StrictConfigurationRecord(CatalogCategorySelectionRecord($0))
        }
    }
}

extension DescriptionCatalogUsageRecord {
    func makeGrammar(languageID: String, categories: [String: Set<String>], morphemes: [Grammar.Morpheme]) throws -> Grammar {
        if builtInRevision != 1 {
            throw Grammar.ValidationError(path: ["catalogUsage", "builtInRevision"],
                                          reason: "unsupported built-in catalog revision \(builtInRevision)")
        }
        let additions = extensions.map { $0.value.makeExtension() }
        let catalog: GrammaticalCatalog
        do {
            catalog = try GrammaticalCatalog.builtInRevision1.adding(additions)
        } catch let error as GrammaticalCatalog.ValidationError {
            throw Grammar.ValidationError(path: ["catalogUsage"] + Self.extensionErrorPath(error.path, in: additions), reason: error.reason)
        }
        let declarations = selections.map { $0.value.makeSelection() }
        do {
            return try Grammar.withCatalog(languageID: languageID, categories: categories, morphemes: morphemes,
                                           catalog: catalog, selections: declarations)
        } catch let error as Grammar.ValidationError where error.path.first == "selections" {
            let path = Self.selectionErrorPath(error.path, in: declarations, catalog: catalog)
            throw Grammar.ValidationError(path: ["catalogUsage"] + path, reason: error.reason)
        }
    }
}

private extension DescriptionCatalogUsageRecord {
    static func extensionErrorPath(_ path: [String], in additions: [GrammaticalCatalog.Extension]) -> [String] {
        guard path.count == 6, path[0] == "extensions", let extensionIndex = Int(path[1]),
              let recordIndex = Int(path[3]) else { return path }
        let contribution = additions[extensionIndex]
        let builtIn = GrammaticalCatalog.builtInRevision1
        let namespaces = Set(additions.map(\.namespace)).union([GrammaticalCatalog.builtInNamespace])
        switch (path[2], path[4]) {
        case ("categories", "evidence"), ("values", "evidence"):
            guard let evidenceIndex = Int(path[5]) else { return path }
            let links = path[2] == "categories" ? contribution.categories[recordIndex].evidence : contribution.values[recordIndex].evidence
            let reference = links[evidenceIndex]
            let keys = Array(builtIn.evidence.keys) + additions.flatMap { $0.evidence.map(\.key) }
            return path + [Self.unknownKeyField(namespace: reference.namespace, id: reference.id,
                                                keys: keys.map { ($0.namespace, $0.id) }, namespaces: namespaces)]
        case ("values", "key") where path[5] == "category":
            let reference = contribution.values[recordIndex].key.category
            let keys = Array(builtIn.categories.keys) + additions.flatMap { $0.categories.map(\.key) }
            return path + [Self.unknownKeyField(namespace: reference.namespace, id: reference.id,
                                                keys: keys.map { ($0.namespace, $0.id) }, namespaces: namespaces)]
        default: return path
        }
    }

    static func extensionRecords(in catalog: GrammaticalCatalog) -> [CatalogExtensionRecord] {
        let builtin = GrammaticalCatalog.builtInNamespace
        let categories = Dictionary(grouping: catalog.categories.values.filter { $0.key.namespace != builtin }, by: \.key.namespace)
        let evidence = Dictionary(grouping: catalog.evidence.values.filter { $0.key.namespace != builtin }, by: \.key.namespace)
        let values = Dictionary(grouping: catalog.values.values.filter { $0.key.namespace != builtin }, by: \.key.namespace)
        let namespaces = Set(categories.keys).union(evidence.keys).union(values.keys).sorted()
        return namespaces.map { namespace in
            let categoryDefinitions = categories[namespace, default: []]
            let valueDefinitions = values[namespace, default: []]
            let sources = evidence[namespace, default: []]
            // Swift groups canonically equivalent spellings together. Choose a byte-stable
            // spelling for the group header and keep each record's key as authored.
            let spellings = categoryDefinitions.map(\.key.namespace) + valueDefinitions.map(\.key.namespace) + sources.map(\.key.namespace)
            let representative = spellings.min { $0.utf8.lexicographicallyPrecedes($1.utf8) } ?? namespace
            return CatalogExtensionRecord(namespace: representative, categories: categoryDefinitions, values: valueDefinitions, evidence: sources)
        }
    }

    static func selectionErrorPath(
        _ path: [String], in declarations: [Grammar.CategorySelection], catalog: GrammaticalCatalog
    ) -> [String] {
        guard path.last == "shared", path.count >= 3, let index = Int(path[1]) else { return path }
        let selection = declarations[index]
        let namespaces = Set(catalog.categories.keys.map(\.namespace)).union(catalog.values.keys.map(\.namespace))
            .union(catalog.evidence.keys.map(\.namespace))
        switch path.count {
        case 3:
            return path + [unknownKeyField(namespace: selection.shared.namespace, id: selection.shared.id,
                                           keys: catalog.categories.keys.map { ($0.namespace, $0.id) }, namespaces: namespaces)]
        case 5:
            guard let valueIndex = Int(path[3]), let value = selection.values[valueIndex].shared else { return path }
            if value.category != selection.shared {
                let field = value.category.namespace == selection.shared.namespace ? "id" : "namespace"
                return path + ["category", field]
            }
            let keys = catalog.values.keys.filter { $0.category == value.category }
            return path + [unknownKeyField(namespace: value.namespace, id: value.id,
                                           keys: keys.map { ($0.namespace, $0.id) }, namespaces: namespaces)]
        default: return path
        }
    }

    /// Attribute an unresolved full key to its namespace when it names no owner,
    /// or when the bare ID is declared only under a different owner.
    static func unknownKeyField(namespace: String, id: String, keys: [(namespace: String, id: String)], namespaces: Set<String>) -> String {
        if keys.contains(where: { $0.id == id }) || !namespaces.contains(namespace) {
            return "namespace"
        }
        return "id"
    }
}

private struct CatalogCategoryDefinitionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case definition, evidence, key, label
    }

    let definition: String
    let evidence: [StrictConfigurationRecord<CatalogNameRecord>]
    let key: StrictConfigurationRecord<CatalogNameRecord>
    let label: String?

    init(_ value: GrammaticalCatalog.CategoryDefinition) {
        definition = value.definition
        evidence = value.evidence.map { StrictConfigurationRecord(CatalogNameRecord($0)) }
        key = StrictConfigurationRecord(CatalogNameRecord(value.key))
        label = value.label
    }
}

private struct CatalogCategorySelectionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case localID, role, scope, shared, values
    }

    let localID: String
    let role: String?
    let scope: String?
    let shared: StrictConfigurationRecord<CatalogNameRecord>
    let values: [StrictConfigurationRecord<CatalogValueSelectionRecord>]

    init(_ selection: Grammar.CategorySelection) {
        localID = selection.localID
        role = selection.role
        scope = selection.scope
        shared = StrictConfigurationRecord(CatalogNameRecord(selection.shared))
        values = selection.values.map { StrictConfigurationRecord(CatalogValueSelectionRecord($0)) }
    }
}

private struct CatalogEvidenceRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case claim, key, language, locator, source
    }

    let claim: String
    let key: StrictConfigurationRecord<CatalogNameRecord>
    let language: String
    let locator: String?
    let source: String

    init(_ evidence: GrammaticalCatalog.Evidence) {
        claim = evidence.claim
        key = StrictConfigurationRecord(CatalogNameRecord(evidence.key))
        language = evidence.language
        locator = evidence.locator
        source = evidence.source
    }
}

private struct CatalogExtensionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case categories, evidence, namespace, values
    }

    let categories: [StrictConfigurationRecord<CatalogCategoryDefinitionRecord>]
    let evidence: [StrictConfigurationRecord<CatalogEvidenceRecord>]
    let namespace: String
    let values: [StrictConfigurationRecord<CatalogValueDefinitionRecord>]

    init(
        namespace: String, categories: [GrammaticalCatalog.CategoryDefinition],
        values: [GrammaticalCatalog.ValueDefinition], evidence: [GrammaticalCatalog.Evidence]
    ) {
        self.categories = categories.sorted { $0.key.id < $1.key.id }.map { StrictConfigurationRecord(CatalogCategoryDefinitionRecord($0)) }
        self.evidence = evidence.sorted { $0.key.id < $1.key.id }.map { StrictConfigurationRecord(CatalogEvidenceRecord($0)) }
        self.namespace = namespace
        self.values = values.sorted {
            ($0.key.category.namespace, $0.key.category.id, $0.key.id) < ($1.key.category.namespace, $1.key.category.id, $1.key.id)
        }.map { StrictConfigurationRecord(CatalogValueDefinitionRecord($0)) }
    }
}

private struct CatalogNameRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, namespace
    }

    let id: String
    let namespace: String

    init(_ key: GrammaticalCatalog.CategoryKey) {
        id = key.id
        namespace = key.namespace
    }

    init(_ key: GrammaticalCatalog.EvidenceKey) {
        id = key.id
        namespace = key.namespace
    }
}

private struct CatalogValueDefinitionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case definition, evidence, key, label
    }

    let definition: String
    let evidence: [StrictConfigurationRecord<CatalogNameRecord>]
    let key: StrictConfigurationRecord<CatalogValueKeyRecord>
    let label: String?

    init(_ value: GrammaticalCatalog.ValueDefinition) {
        definition = value.definition
        evidence = value.evidence.map { StrictConfigurationRecord(CatalogNameRecord($0)) }
        key = StrictConfigurationRecord(CatalogValueKeyRecord(value.key))
        label = value.label
    }
}

private struct CatalogValueKeyRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case category, id, namespace
    }

    let category: StrictConfigurationRecord<CatalogNameRecord>
    let id: String
    let namespace: String

    init(_ key: GrammaticalCatalog.ValueKey) {
        category = StrictConfigurationRecord(CatalogNameRecord(key.category))
        id = key.id
        namespace = key.namespace
    }
}

private struct CatalogValueSelectionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case localID, refinement, shared
    }

    let localID: String
    let refinement: String?
    let shared: StrictConfigurationRecord<CatalogValueKeyRecord>?

    init(_ selection: Grammar.ValueSelection) {
        localID = selection.localID
        refinement = selection.refinement
        shared = selection.shared.map { StrictConfigurationRecord(CatalogValueKeyRecord($0)) }
    }
}

extension CatalogCategoryDefinitionRecord {
    static var nonnullOptionalFields: [CodingKeys] { [.label] }

    func makeDefinition() -> GrammaticalCatalog.CategoryDefinition {
        .init(key: key.value.categoryKey, definition: definition, evidence: evidence.map(\.value.evidenceKey), label: label)
    }
}

extension CatalogCategorySelectionRecord {
    static var nonnullOptionalFields: [CodingKeys] { [.role, .scope] }

    func makeSelection() -> Grammar.CategorySelection {
        .init(localID: localID, shared: shared.value.categoryKey, role: role, scope: scope, values: values.map { $0.value.makeSelection() })
    }
}

extension CatalogEvidenceRecord {
    static var nonnullOptionalFields: [CodingKeys] { [.locator] }

    func makeEvidence() -> GrammaticalCatalog.Evidence {
        .init(key: key.value.evidenceKey, source: source, language: language, claim: claim, locator: locator)
    }
}

extension CatalogExtensionRecord {
    func makeExtension() -> GrammaticalCatalog.Extension {
        .init(namespace: namespace, categories: categories.map { $0.value.makeDefinition() },
              values: values.map { $0.value.makeDefinition() }, evidence: evidence.map { $0.value.makeEvidence() })
    }
}

extension CatalogNameRecord {
    var categoryKey: GrammaticalCatalog.CategoryKey { .init(namespace: namespace, id: id) }

    var evidenceKey: GrammaticalCatalog.EvidenceKey { .init(namespace: namespace, id: id) }
}

extension CatalogValueDefinitionRecord {
    static var nonnullOptionalFields: [CodingKeys] { [.label] }

    func makeDefinition() -> GrammaticalCatalog.ValueDefinition {
        .init(key: key.value.makeKey(), definition: definition, evidence: evidence.map(\.value.evidenceKey), label: label)
    }
}

extension CatalogValueKeyRecord {
    func makeKey() -> GrammaticalCatalog.ValueKey {
        .init(category: category.value.categoryKey, namespace: namespace, id: id)
    }
}

extension CatalogValueSelectionRecord {
    static var nonnullOptionalFields: [CodingKeys] { [.refinement, .shared] }

    func makeSelection() -> Grammar.ValueSelection {
        .init(localID: localID, shared: shared?.value.makeKey(), refinement: refinement)
    }
}
