public extension AllophonicRule {
    /// A conditional feature assignment evaluated on one occurrence, alongside other matching assignments.
    struct FeatureChange: Codable, Hashable, Sendable {
        public enum Operation: Codable, Hashable, Sendable {
            case copy(SurfaceFeature, from: Neighbour)
            case copyFromTrigger(SurfaceFeature)
            case set(SurfaceFeatureValue)
        }

        public let conditions: Set<Condition>
        public let operation: Operation
        public let stageID: ProcessStage.ID?
        public let trigger: SegmentSearch?

        public init(conditions: Set<Condition>, operation: Operation) {
            self.init(conditions: conditions, stageID: nil, trigger: nil, operation: operation)
        }

        public init(conditions: Set<Condition>, stageID: ProcessStage.ID? = nil, trigger: SegmentSearch? = nil, operation: Operation) {
            self.conditions = conditions
            self.operation = operation
            self.stageID = stageID
            self.trigger = trigger
        }
    }
}

public extension AllophonicRule.FeatureChange {
    init(from decoder: Decoder) throws {
        try self.init(from: decoder, onReference: { _, _ in })
    }

    func encode(to encoder: Encoder) throws {
        if operation.requiresTrigger && trigger == nil {
            throw EncodingError.invalidValue(self, .init(codingPath: encoder.codingPath + [CodingKeys.trigger],
                                                         debugDescription: "copyFromTrigger requires a trigger"))
        }
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(conditions.sortedForEncoding, forKey: .conditions)
        try fields.encode(operation, forKey: .operation)
        try fields.encodeIfPresent(stageID, forKey: .stage)
        try fields.encodeIfPresent(trigger, forKey: .trigger)
    }
}

extension AllophonicRule.FeatureChange {
    init(from decoder: Decoder, onReference: @escaping (SurfaceRuleReference, [CodingKey]) -> Void) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let version = decoder.userInfo[.languageConfigurationVersion] as? Int
        if let version, version < 12, let key = [CodingKeys.stage, .trigger].first(where: fields.contains) {
            throw DecodingError.dataCorruptedError(forKey: key, in: fields, debugDescription: "\(key.stringValue) requires configuration schema version 12")
        }
        stageID = fields.contains(.stage) ? try fields.decode(String.self, forKey: .stage) : nil
        if let stageID { onReference(.stage(stageID), decoder.codingPath + [CodingKeys.stage]) }
        if fields.contains(.trigger) {
            trigger = try SegmentSearch(from: fields.superDecoder(forKey: .trigger)) { match, path in onReference(.search(match), path) }
        } else {
            trigger = nil
        }
        conditions = try fields.decodeUniqueSet(of: AllophonicRule.Condition.self, forKey: .conditions,
                                                duplicateDescription: "duplicate allophonic condition") { item in
            try AllophonicRule.Condition(from: item) { condition, path in onReference(.condition(condition), path) }
        }
        operation = try fields.decode(Operation.self, forKey: .operation)
        if operation.requiresTrigger && trigger == nil {
            throw DecodingError.keyNotFound(CodingKeys.trigger, .init(codingPath: decoder.codingPath, debugDescription: "copyFromTrigger requires a trigger"))
        }
    }

    func precedesForEncoding(_ other: Self) -> Bool {
        if operation != other.operation { return operation.sortKey.lexicographicallyPrecedes(other.operation.sortKey) }
        if conditions != other.conditions { return conditions.precedesForEncoding(other.conditions) }
        switch (stageID, other.stageID) {
        case (nil, .some): return true
        case (.some, nil): return false
        case let (left?, right?) where left != right: return left < right
        default: break
        }
        switch (trigger, other.trigger) {
        case (nil, .some): return true
        case let (left?, right?): return left.precedesForEncoding(right)
        default: return false
        }
    }

    func visitReferences(_ visit: (SurfaceRuleReference, [String]) throws -> Void) rethrows {
        if let stageID { try visit(.stage(stageID), ["stage"]) }
        try trigger?.visitMatchers { match, path in try visit(.search(match), ["trigger"] + path) }
        try conditions.sortedForEncoding.enumerated().forEach { index, condition in
            try visit(.condition(condition), ["conditions", String(index), "matches", "value"])
        }
    }
}

private extension AllophonicRule.FeatureChange {
    enum CodingKeys: String, CodingKey {
        case conditions, operation, stage, trigger
    }
}

public extension AllophonicRule.FeatureChange.Operation {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        let allowed: Set<CodingKeys> = switch kind {
        case .copy: [.kind, .feature, .from]
        case .copyFromTrigger: [.kind, .feature]
        case .set: [.kind, .value]
        }
        if let key = fields.allKeys.first(where: { !allowed.contains($0) }) {
            throw DecodingError.dataCorruptedError(forKey: key, in: fields, debugDescription: "unexpected field for \(kind.rawValue)")
        }
        switch kind {
        case .copy:
            self = try .copy(fields.decode(SurfaceFeature.self, forKey: .feature),
                             from: fields.decode(AllophonicRule.Neighbour.self, forKey: .from))
        case .copyFromTrigger:
            if let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 12 {
                throw DecodingError.dataCorruptedError(forKey: .kind, in: fields, debugDescription: "copyFromTrigger requires configuration schema version 12")
            }
            self = try .copyFromTrigger(fields.decode(SurfaceFeature.self, forKey: .feature))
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
        case let .copyFromTrigger(feature):
            try fields.encode(Kind.copyFromTrigger, forKey: .kind)
            try fields.encode(feature, forKey: .feature)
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
        case let .copy(feature, _), let .copyFromTrigger(feature): feature
        case let .set(value): value.feature
        }
    }

    var requiresTrigger: Bool {
        switch self {
        case .copyFromTrigger: true
        case .copy, .set: false
        }
    }

    var sortKey: [String] {
        switch self {
        case let .copy(feature, from: source): [Kind.copy.rawValue, feature.rawValue, source.direction.rawValue, source.domain.rawValue]
        case let .copyFromTrigger(feature): [Kind.copyFromTrigger.rawValue, feature.rawValue]
        case let .set(value): [Kind.set.rawValue] + value.sortKey
        }
    }
}

private extension AllophonicRule.FeatureChange.Operation {
    enum CodingKeys: String, CodingKey {
        case feature, from, kind, value
    }

    enum Kind: String, Codable {
        case copy, copyFromTrigger, set
    }
}

/// The same validation applies to the authored file path and the canonical in-memory path.
enum SurfaceRuleReference {
    case condition(AllophonicRule.Condition)
    case search(Phoneme.Match)
    case stage(ProcessStage.ID)

    func invalidReason(
        in inventory: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass], stageIDs: Set<ProcessStage.ID>
    ) -> String? {
        switch self {
        case let .condition(condition): condition.invalidReference(in: inventory, classes: classes)
        case let .search(.id(id)) where inventory[id] == nil: "unknown search phoneme with id `\(id)`"
        case let .search(.memberOf(id)) where classes[id] == nil: "unknown search phoneme class with id `\(id)`"
        case let .stage(id) where !stageIDs.contains(id): "unknown process stage with id `\(id)`"
        case .search, .stage: nil
        }
    }
}
