public extension Phoneme.Test {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)

        func value<Value: Decodable>() throws -> Value {
            try fields.decode(Value.self, forKey: .value)
        }

        func position() throws -> QualityPosition {
            try fields.decode(QualityPosition.self, forKey: .at)
        }

        switch kind {
        case .consonantAirstream: self = try .consonantAirstream(value())
        case .consonantAspiration: self = try .consonantAspiration(value())
        case .consonantManner: self = try .consonantManner(value())
        case .consonantPrimaryPlace: self = try .consonantPrimaryPlace(value())
        case .consonantSecondaryArticulation: self = try .consonantSecondaryArticulation(value())
        case .isConsonant: self = .isConsonant
        case .isVowel: self = .isVowel
        case .nasality: self = try .nasality(value())
        case .phonation: self = try .phonation(value())
        case .quantity: self = try .quantity(value())
        case .vowelBackness: self = try .vowelBackness(value(), at: position())
        case .vowelHeight: self = try .vowelHeight(value(), at: position())
        case .vowelRounding: self = try .vowelRounding(value(), at: position())
        case .vowelTongueRoot: self = try .vowelTongueRoot(value(), at: position())
        }

        let payload = encodedFields
        if payload.value == nil && fields.contains(.value) {
            throw DecodingError.dataCorruptedError(forKey: .value, in: fields, debugDescription: "unexpected value for \(kind.rawValue)")
        }
        if payload.position == nil && fields.contains(.at) {
            throw DecodingError.dataCorruptedError(forKey: .at, in: fields, debugDescription: "unexpected at for \(kind.rawValue)")
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        let payload = encodedFields
        try fields.encode(payload.kind, forKey: .kind)
        try fields.encodeIfPresent(payload.value, forKey: .value)
        try fields.encodeIfPresent(payload.position, forKey: .at)
    }

    func matches(_ phoneme: Phoneme) -> Bool {
        switch self {
        case let .consonantAirstream(value): phoneme.kind.consonantDescription?.airstream == value
        case let .consonantAspiration(value): phoneme.kind.consonantDescription?.aspiration == value
        case let .consonantManner(value): phoneme.kind.consonantDescription?.manner == value
        case let .consonantPrimaryPlace(value): phoneme.kind.consonantDescription?.primaryPlaces.contains(value) == true
        case let .consonantSecondaryArticulation(value): phoneme.kind.consonantDescription?.secondaryArticulations.contains(value) == true
        case .isConsonant: phoneme.kind.consonantDescription != nil
        case .isVowel: phoneme.kind.consonantDescription == nil
        case let .nasality(value): phoneme.nasality == value
        case let .phonation(value): phoneme.phonation == value
        case let .quantity(value): phoneme.quantity == value
        case let .vowelBackness(value, at: position): phoneme.kind.vowelQuality(at: position)?.backness == value
        case let .vowelHeight(value, at: position): phoneme.kind.vowelQuality(at: position)?.height == value
        case let .vowelRounding(value, at: position): phoneme.kind.vowelQuality(at: position)?.rounding == value
        case let .vowelTongueRoot(value, at: position): phoneme.kind.vowelQuality(at: position)?.tongueRoot == value
        }
    }
}

extension Phoneme.Test {
    var sortKey: (String, String, String) {
        let payload = encodedFields
        return (payload.kind.rawValue, payload.value ?? "", payload.position?.rawValue ?? "")
    }
}

private extension Phoneme.Test {
    enum CodingKeys: String, CodingKey {
        case at, kind, value
    }

    enum Kind: String, Codable {
        case consonantAirstream, consonantAspiration, consonantManner, consonantPrimaryPlace, consonantSecondaryArticulation
        case isConsonant, isVowel, nasality, phonation, quantity, vowelBackness, vowelHeight, vowelRounding, vowelTongueRoot
    }

    var encodedFields: (kind: Kind, value: String?, position: QualityPosition?) {
        switch self {
        case let .consonantAirstream(value): (.consonantAirstream, value.rawValue, nil)
        case let .consonantAspiration(value): (.consonantAspiration, value.rawValue, nil)
        case let .consonantManner(value): (.consonantManner, value.rawValue, nil)
        case let .consonantPrimaryPlace(value): (.consonantPrimaryPlace, value.rawValue, nil)
        case let .consonantSecondaryArticulation(value): (.consonantSecondaryArticulation, value.rawValue, nil)
        case .isConsonant: (.isConsonant, nil, nil)
        case .isVowel: (.isVowel, nil, nil)
        case let .nasality(value): (.nasality, value.rawValue, nil)
        case let .phonation(value): (.phonation, value.rawValue, nil)
        case let .quantity(value): (.quantity, value.rawValue, nil)
        case let .vowelBackness(value, at: position): (.vowelBackness, value.rawValue, position)
        case let .vowelHeight(value, at: position): (.vowelHeight, value.rawValue, position)
        case let .vowelRounding(value, at: position): (.vowelRounding, value.rawValue, position)
        case let .vowelTongueRoot(value, at: position): (.vowelTongueRoot, value.rawValue, position)
        }
    }
}

private extension Phoneme.Kind {
    var consonantDescription: Consonant? {
        switch self {
        case let .consonant(description): description
        case .vowel: nil
        }
    }

    func vowelQuality(at position: Phoneme.Test.QualityPosition) -> Vowel.Quality? {
        switch self {
        case .consonant: nil
        case let .vowel(vowel):
            switch position {
            case .final: vowel.subsequentQualities.last ?? vowel.initialQuality
            case .initial: vowel.initialQuality
            }
        }
    }
}
