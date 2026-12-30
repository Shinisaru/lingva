import Foundation

/// Shared grammatical definitions and their supporting references.
/// A catalog describes available distinctions. A variety licenses their local use.
public struct GrammaticalCatalog: Equatable, Sendable {
    public struct CategoryDefinition: Equatable, Sendable {
        public let definition: String
        public let evidence: [EvidenceKey]
        public let key: CategoryKey
        public let label: String?

        public init(key: CategoryKey, definition: String, evidence: [EvidenceKey], label: String? = nil) {
            self.definition = definition
            self.evidence = evidence
            self.key = key
            self.label = label
        }
    }

    public struct CategoryKey: Hashable, Sendable {
        public let id: String
        public let namespace: String

        public init(namespace: String, id: String) {
            self.id = id
            self.namespace = namespace
        }
    }

    /// An authored claim with a reference a reviewer can check.
    public struct Evidence: Equatable, Sendable {
        public let claim: String
        public let key: EvidenceKey
        public let language: String
        public let locator: String?
        public let source: String

        public init(key: EvidenceKey, source: String, language: String, claim: String, locator: String? = nil) {
            self.claim = claim
            self.key = key
            self.language = language
            self.locator = locator
            self.source = source
        }
    }

    public struct EvidenceKey: Hashable, Sendable {
        public let id: String
        public let namespace: String

        public init(namespace: String, id: String) {
            self.id = id
            self.namespace = namespace
        }
    }

    /// Contributions authored in one namespace.
    /// A value may extend a category owned by another namespace.
    public struct Extension: Equatable, Sendable {
        public let categories: [CategoryDefinition]
        public let evidence: [Evidence]
        public let namespace: String
        public let values: [ValueDefinition]

        public init(namespace: String, categories: [CategoryDefinition], values: [ValueDefinition], evidence: [Evidence]) {
            self.categories = categories
            self.evidence = evidence
            self.namespace = namespace
            self.values = values
        }
    }

    public struct ValidationError: Equatable, LocalizedError {
        public let path: [String]
        public let reason: String

        public init(path: [String], reason: String) {
            self.path = path
            self.reason = reason
        }
    }

    public struct ValueDefinition: Equatable, Sendable {
        public let definition: String
        public let evidence: [EvidenceKey]
        public let key: ValueKey
        public let label: String?

        public init(key: ValueKey, definition: String, evidence: [EvidenceKey], label: String? = nil) {
            self.definition = definition
            self.evidence = evidence
            self.key = key
            self.label = label
        }
    }

    public struct ValueKey: Hashable, Sendable {
        public let category: CategoryKey
        public let id: String
        /// The contributor of the value. The category can have a different owner.
        public let namespace: String

        public init(category: CategoryKey, namespace: String, id: String) {
            self.category = category
            self.id = id
            self.namespace = namespace
        }
    }

    public static let builtIn = builtInRevision1
    public static let builtInNamespace = "built-in"
    public let categories: [CategoryKey: CategoryDefinition]
    public let evidence: [EvidenceKey: Evidence]
    public let values: [ValueKey: ValueDefinition]

    // Keep this snapshot available independently of the default catalog used by new callers.
    static let builtInRevision1: Self = {
        let empty = Self(categories: [:], evidence: [:], values: [:])
        do {
            return try empty.adding([builtInDefinitions], allowsBuiltIn: true)
        } catch {
            preconditionFailure("Invalid built-in grammatical catalog: \(error.localizedDescription)")
        }
    }()

    public init() {
        self = Self.builtIn
    }

    private init(
        categories: [CategoryKey: CategoryDefinition], evidence: [EvidenceKey: Evidence], values: [ValueKey: ValueDefinition]
    ) {
        self.categories = categories
        self.evidence = evidence
        self.values = values
    }
}

public extension GrammaticalCatalog {
    /// Returns a catalog with the supplied contributions. All references resolve against
    /// the combined input. Validation checks structure and leaves attestation to a reviewer.
    func adding(_ extensions: [Extension]) throws -> Self {
        try adding(extensions, allowsBuiltIn: false)
    }
}

public extension GrammaticalCatalog.CategoryKey {
    static func builtIn(_ id: String) -> Self {
        Self(namespace: GrammaticalCatalog.builtInNamespace, id: id)
    }

    func builtInValue(_ id: String) -> GrammaticalCatalog.ValueKey {
        .init(category: self, namespace: GrammaticalCatalog.builtInNamespace, id: id)
    }
}

public extension GrammaticalCatalog.ValidationError {
    var errorDescription: String? {
        "\(path.joined(separator: "/")): \(reason)"
    }
}

private extension GrammaticalCatalog {
    static func index<Definition, Key: Hashable>(
        _ extensions: [Extension], field: String, records: KeyPath<Extension, [Definition]>,
        key: KeyPath<Definition, Key>, id: KeyPath<Key, String>, namespace: KeyPath<Key, String>,
        in existing: [Key: Definition]
    ) throws -> [Key: Definition] {
        try extensions.enumerated().reduce(into: existing) { result, bundle in
            try bundle.element[keyPath: records].enumerated().forEach { record in
                let keyPath = ["extensions", String(bundle.offset), field, String(record.offset), "key"]
                let definitionKey = record.element[keyPath: key]
                if result[definitionKey] != nil {
                    throw ValidationError(path: keyPath, reason: "duplicate catalog key")
                }
                if definitionKey[keyPath: id].allSatisfy(\.isWhitespace) {
                    throw ValidationError(path: keyPath + ["id"], reason: "catalog ID must not be blank")
                }
                if definitionKey[keyPath: namespace] != bundle.element.namespace {
                    throw ValidationError(path: keyPath + ["namespace"], reason: "catalog key belongs to another namespace")
                }
                result[definitionKey] = record.element
            }
        }
    }

    static func requireText(_ text: String, at path: [String]) throws {
        if text.allSatisfy(\.isWhitespace) {
            throw ValidationError(path: path, reason: "required text must not be blank")
        }
    }

    static func validate(
        definition: String, links: [EvidenceKey], evidence: [EvidenceKey: Evidence], at path: [String]
    ) throws {
        try requireText(definition, at: path + ["definition"])
        if links.isEmpty {
            throw ValidationError(path: path + ["evidence"], reason: "a catalog definition requires supporting evidence")
        }
        try links.enumerated().forEach { link in
            if evidence[link.element] == nil {
                throw ValidationError(path: path + ["evidence", String(link.offset)], reason: "unknown catalog evidence key")
            }
        }
    }

    func adding(_ extensions: [Extension], allowsBuiltIn: Bool) throws -> Self {
        try extensions.enumerated().forEach { bundle in
            let path = ["extensions", String(bundle.offset), "namespace"]
            try Self.requireText(bundle.element.namespace, at: path)
            if !allowsBuiltIn && bundle.element.namespace == Self.builtInNamespace {
                throw ValidationError(path: path, reason: "the built-in namespace is reserved")
            }
        }

        let categories = try Self.index(extensions, field: "categories", records: \.categories, key: \.key,
                                        id: \.id, namespace: \.namespace, in: self.categories)
        let evidence = try Self.index(extensions, field: "evidence", records: \.evidence, key: \.key,
                                      id: \.id, namespace: \.namespace, in: self.evidence)
        let values = try Self.index(extensions, field: "values", records: \.values, key: \.key,
                                    id: \.id, namespace: \.namespace, in: self.values)
        try extensions.enumerated().forEach { bundle in
            let path = ["extensions", String(bundle.offset)]
            try bundle.element.categories.enumerated().forEach { record in
                try Self.validate(definition: record.element.definition, links: record.element.evidence,
                                  evidence: evidence, at: path + ["categories", String(record.offset)])
            }
            try bundle.element.evidence.enumerated().forEach { record in
                let field = path + ["evidence", String(record.offset)]
                try Self.requireText(record.element.claim, at: field + ["claim"])
                try Self.requireText(record.element.language, at: field + ["language"])
                try Self.requireText(record.element.source, at: field + ["source"])
            }
            try bundle.element.values.enumerated().forEach { record in
                let field = path + ["values", String(record.offset)]
                if categories[record.element.key.category] == nil {
                    throw ValidationError(path: field + ["key", "category"], reason: "unknown catalog category key")
                }
                try Self.validate(definition: record.element.definition, links: record.element.evidence,
                                  evidence: evidence, at: field)
            }
        }
        return Self(categories: categories, evidence: evidence, values: values)
    }
}
