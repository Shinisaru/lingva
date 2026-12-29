struct DescriptionFeatureRuleRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case allowedValues, id, require, when
    }

    private let allowedValues: [String]?
    private let id: String
    private let require: String
    private let when: DescriptionLiteralMap<[String]>

    init(_ rule: WordStructure.FeatureRule) {
        allowedValues = rule.allowedValues?.sorted()
        id = rule.id
        require = rule.require
        when = DescriptionLiteralMap(rule.when.mapValues { $0.sorted() })
    }
}

extension DescriptionFeatureRuleRecord {
    static var nonnullOptionalFields: [CodingKeys] { [.allowedValues] }

    func makeRule(categories: [String: Set<String>], at path: [String]) throws -> WordStructure.FeatureRule {
        let conditions = try when.value.sorted { $0.key < $1.key }.reduce(into: [String: Set<String>]()) { result, condition in
            result[condition.key] = try Self.makeValues(condition.value, declared: categories[condition.key],
                                                        at: path + ["when", condition.key])
        }
        let allowed = try allowedValues.map { try Self.makeValues($0, declared: categories[require], at: path + ["allowedValues"]) }
        return .init(id: id, when: conditions, require: require, allowedValues: allowed)
    }
}

private extension DescriptionFeatureRuleRecord {
    // Preserve positions before the domain rule's set representation discards them.
    static func makeValues(_ values: [String], declared: Set<String>?, at path: [String]) throws -> Set<String> {
        try values.enumerated().reduce(into: Set<String>()) { result, item in
            let field = path + [String(item.offset)]
            if !result.insert(item.element).inserted {
                throw Grammar.ValidationError(path: field, reason: "duplicate value `\(item.element)`")
            }
            if declared?.contains(item.element) == false {
                throw Grammar.ValidationError(path: field, reason: "undeclared value `\(item.element)`")
            }
        }
    }
}
