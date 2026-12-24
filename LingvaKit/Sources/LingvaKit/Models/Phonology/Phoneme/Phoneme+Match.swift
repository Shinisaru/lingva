public extension Phoneme.Match {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        if (kind == .memberOf || kind == .feature), let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 5 {
            throw DecodingError.dataCorruptedError(
                forKey: .kind, in: fields, debugDescription: "this neighbour match requires configuration schema version 5 or later"
            )
        }
        switch kind {
        case .consonantManner, .consonantPrimaryPlace, .nasality: self = .feature(try Phoneme.Test(from: decoder))
        case .feature: self = .feature(try fields.decode(Phoneme.Test.self, forKey: .value))
        case .id: self = .id(try fields.decode(Phoneme.ID.self, forKey: .value))
        case .memberOf: self = .memberOf(try fields.decode(PhonemeClass.ID.self, forKey: .value))
        }
    }

    @available(*, deprecated, message: "Use .feature(.consonant(.manner(value)))")
    static func consonantManner(_ value: Consonant.MannerOfArticulation) -> Self {
        .feature(.consonant(.manner(value)))
    }

    @available(*, deprecated, message: "Use .feature(.consonant(.primaryPlace(value)))")
    static func consonantPrimaryPlace(_ value: Consonant.PlaceOfArticulation) -> Self {
        .feature(.consonant(.primaryPlace(value)))
    }

    @available(*, deprecated, message: "Use .feature(.nasality(value))")
    static func nasality(_ value: Phoneme.Nasality) -> Self {
        .feature(.nasality(value))
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .feature(test) where !requiresClassSchema:
            try test.encode(to: encoder)
        case let .feature(test):
            try fields.encode(Kind.feature, forKey: .kind)
            try fields.encode(test, forKey: .value)
        case let .id(id):
            try fields.encode(Kind.id, forKey: .kind)
            try fields.encode(id, forKey: .value)
        case let .memberOf(id):
            try fields.encode(Kind.memberOf, forKey: .kind)
            try fields.encode(id, forKey: .value)
        }
    }
}

extension Phoneme.Match {
    func matches(_ phoneme: Phoneme, classes: [PhonemeClass.ID: PhonemeClass]) -> Bool {
        switch self {
        case let .feature(test): test.matches(phoneme)
        case let .id(id): phoneme.id == id
        case let .memberOf(id): classes[id]?.contains(phoneme) == true
        }
    }

    var requiresClassSchema: Bool {
        switch self {
        case .feature(.consonant(.manner)), .feature(.consonant(.primaryPlace)), .feature(.nasality), .id: false
        case .feature, .memberOf: true
        }
    }

    var sortKey: (String, String, String) {
        switch self {
        case let .feature(test): test.sortKey
        case let .id(id): (Kind.id.rawValue, id, "")
        case let .memberOf(id): (Kind.memberOf.rawValue, id, "")
        }
    }
}

private extension Phoneme.Match {
    enum CodingKeys: String, CodingKey {
        case kind, value
    }

    enum Kind: String, Codable {
        case consonantManner, consonantPrimaryPlace, feature, id, memberOf, nasality
    }
}
