public extension AllophonicRule {
    /// A conditional feature assignment evaluated on one occurrence, alongside other matching assignments.
    struct FeatureChange: Codable, Hashable, Sendable {
        public enum Operation: Codable, Hashable, Sendable {
            case copy(SurfaceFeature, from: Neighbour)
            case set(SurfaceFeatureValue)
        }

        public let conditions: Set<Condition>
        public let operation: Operation

        public init(conditions: Set<Condition>, operation: Operation) {
            self.conditions = conditions
            self.operation = operation
        }
    }
}

public extension AllophonicRule.FeatureChange {
    init(from decoder: Decoder) throws {
        try self.init(from: decoder, decodeCondition: AllophonicRule.Condition.init(from:))
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(conditions.sortedForEncoding, forKey: .conditions)
        try fields.encode(operation, forKey: .operation)
    }
}

extension AllophonicRule.FeatureChange {
    init(from decoder: Decoder, decodeCondition: @escaping (Decoder) throws -> AllophonicRule.Condition) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        conditions = try fields.decodeUniqueSet(of: AllophonicRule.Condition.self, forKey: .conditions,
                                                duplicateDescription: "duplicate allophonic condition", using: decodeCondition)
        operation = try fields.decode(Operation.self, forKey: .operation)
    }

    func precedesForEncoding(_ other: Self) -> Bool {
        if operation != other.operation { return operation.sortKey.lexicographicallyPrecedes(other.operation.sortKey) }
        return conditions.precedesForEncoding(other.conditions)
    }
}

private extension AllophonicRule.FeatureChange {
    enum CodingKeys: String, CodingKey {
        case conditions, operation
    }
}

public extension AllophonicRule.FeatureChange.Operation {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        let allowed: Set<CodingKeys> = kind == .copy ? [.kind, .feature, .from] : [.kind, .value]
        if let key = fields.allKeys.first(where: { !allowed.contains($0) }) {
            throw DecodingError.dataCorruptedError(forKey: key, in: fields, debugDescription: "unexpected field for \(kind.rawValue)")
        }
        switch kind {
        case .copy:
            self = try .copy(fields.decode(SurfaceFeature.self, forKey: .feature),
                             from: fields.decode(AllophonicRule.Neighbour.self, forKey: .from))
        case .set:
            let value = try fields.decode(SurfaceFeatureValue.self, forKey: .value)
            if !value.isConcrete {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath + [CodingKeys.value, CodingKeys.value],
                                                        debugDescription: "set requires a concrete feature value"))
            }
            self = .set(value)
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .copy(feature, from: source):
            try fields.encode(Kind.copy, forKey: .kind)
            try fields.encode(feature, forKey: .feature)
            try fields.encode(source, forKey: .from)
        case let .set(value):
            if !value.isConcrete {
                throw EncodingError.invalidValue(value, .init(codingPath: encoder.codingPath + [CodingKeys.value, CodingKeys.value],
                                                              debugDescription: "set requires a concrete feature value"))
            }
            try fields.encode(Kind.set, forKey: .kind)
            try fields.encode(value, forKey: .value)
        }
    }
}

extension AllophonicRule.FeatureChange.Operation {
    var feature: SurfaceFeature {
        switch self {
        case let .copy(feature, _): feature
        case let .set(value): value.feature
        }
    }

    var sortKey: [String] {
        switch self {
        case let .copy(feature, from: source): [Kind.copy.rawValue, feature.rawValue, source.direction.rawValue, source.domain.rawValue]
        case let .set(value): [Kind.set.rawValue] + value.sortKey
        }
    }
}

private extension AllophonicRule.FeatureChange.Operation {
    enum CodingKeys: String, CodingKey {
        case feature, from, kind, value
    }

    enum Kind: String, Codable {
        case copy, set
    }
}
