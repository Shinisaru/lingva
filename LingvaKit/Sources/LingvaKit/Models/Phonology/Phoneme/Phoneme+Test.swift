public extension Phoneme.Test {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)

        func value<Value: Decodable>() throws -> Value {
            try fields.decode(Value.self, forKey: .value)
        }

        func position() throws -> Vowel.Test.QualityPosition {
            try fields.decode(Vowel.Test.QualityPosition.self, forKey: .at)
        }

        switch kind {
        case .consonantAirstream: self = try .consonant(.airstream(value()))
        case .consonantAspiration: self = try .consonant(.aspiration(value()))
        case .consonantManner: self = try .consonant(.manner(value()))
        case .consonantPrimaryPlace: self = try .consonant(.primaryPlace(value()))
        case .consonantSecondaryArticulation: self = try .consonant(.secondaryArticulation(value()))
        case .isConsonant: self = .isConsonant
        case .isVowel: self = .isVowel
        case .nasality: self = try .nasality(value())
        case .phonation: self = try .phonation(value())
        case .quantity: self = try .quantity(value())
        case .vowelBackness: self = try .vowel(.backness(value(), at: position()))
        case .vowelHeight: self = try .vowel(.height(value(), at: position()))
        case .vowelRounding: self = try .vowel(.rounding(value(), at: position()))
        case .vowelTongueRoot: self = try .vowel(.tongueRoot(value(), at: position()))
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
        case let .consonant(.airstream(value)): phoneme.kind.consonantDescription?.airstream == value
        case let .consonant(.aspiration(value)): phoneme.kind.consonantDescription?.aspiration == value
        case let .consonant(.manner(value)): phoneme.kind.consonantDescription?.manner == value
        case let .consonant(.primaryPlace(value)): phoneme.kind.consonantDescription?.primaryPlaces.contains(value) == true
        case let .consonant(.secondaryArticulation(value)): phoneme.kind.consonantDescription?.secondaryArticulations.contains(value) == true
        case .isConsonant: phoneme.kind.consonantDescription != nil
        case .isVowel: phoneme.kind.consonantDescription == nil
        case let .nasality(value): phoneme.nasality == value
        case let .phonation(value): phoneme.phonation == value
        case let .quantity(value): phoneme.quantity == value
        case let .vowel(.backness(value, at: position)): phoneme.kind.vowelQuality(at: position)?.backness == value
        case let .vowel(.height(value, at: position)): phoneme.kind.vowelQuality(at: position)?.height == value
        case let .vowel(.rounding(value, at: position)): phoneme.kind.vowelQuality(at: position)?.rounding == value
        case let .vowel(.tongueRoot(value, at: position)): phoneme.kind.vowelQuality(at: position)?.tongueRoot == value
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

    var encodedFields: (kind: Kind, value: String?, position: Vowel.Test.QualityPosition?) {
        switch self {
        case let .consonant(.airstream(value)): (.consonantAirstream, value.rawValue, nil)
        case let .consonant(.aspiration(value)): (.consonantAspiration, value.rawValue, nil)
        case let .consonant(.manner(value)): (.consonantManner, value.rawValue, nil)
        case let .consonant(.primaryPlace(value)): (.consonantPrimaryPlace, value.rawValue, nil)
        case let .consonant(.secondaryArticulation(value)): (.consonantSecondaryArticulation, value.rawValue, nil)
        case .isConsonant: (.isConsonant, nil, nil)
        case .isVowel: (.isVowel, nil, nil)
        case let .nasality(value): (.nasality, value.rawValue, nil)
        case let .phonation(value): (.phonation, value.rawValue, nil)
        case let .quantity(value): (.quantity, value.rawValue, nil)
        case let .vowel(.backness(value, at: position)): (.vowelBackness, value.rawValue, position)
        case let .vowel(.height(value, at: position)): (.vowelHeight, value.rawValue, position)
        case let .vowel(.rounding(value, at: position)): (.vowelRounding, value.rawValue, position)
        case let .vowel(.tongueRoot(value, at: position)): (.vowelTongueRoot, value.rawValue, position)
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

    func vowelQuality(at position: Vowel.Test.QualityPosition) -> Vowel.Quality? {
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
