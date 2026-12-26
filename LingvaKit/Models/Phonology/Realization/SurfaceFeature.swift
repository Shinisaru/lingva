/// An inventory feature that an allophonic change can write on a segment occurrence.
public enum SurfaceFeature: String, Codable, Hashable, Sendable {
    case nasality, primaryPlaces, quantity
}

public enum SurfaceFeatureValue: Codable, Hashable, Sendable {
    case nasality(Phoneme.Nasality)
    case primaryPlaces(Set<Consonant.PlaceOfArticulation>)
    case quantity(Phoneme.SegmentalQuantity)
}

public extension SurfaceFeatureValue {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        switch try fields.decode(SurfaceFeature.self, forKey: .kind) {
        case .nasality: self = try .nasality(fields.decode(Phoneme.Nasality.self, forKey: .value))
        case .primaryPlaces:
            let places = try fields.decodeUniqueSet(of: Consonant.PlaceOfArticulation.self, forKey: .value)
            if places.isEmpty {
                throw DecodingError.dataCorruptedError(forKey: .value, in: fields, debugDescription: "primary places must be nonempty")
            }
            self = .primaryPlaces(places)
        case .quantity: self = try .quantity(fields.decode(Phoneme.SegmentalQuantity.self, forKey: .value))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(feature, forKey: .kind)
        switch self {
        case let .nasality(nasality): try fields.encode(nasality, forKey: .value)
        case let .primaryPlaces(places):
            if places.isEmpty {
                throw EncodingError.invalidValue(self, .init(codingPath: encoder.codingPath + [CodingKeys.value], debugDescription: "primary places must be nonempty"))
            }
            try fields.encode(places.sorted { $0.rawValue < $1.rawValue }, forKey: .value)
        case let .quantity(quantity): try fields.encode(quantity, forKey: .value)
        }
    }
}

extension SurfaceFeatureValue {
    var feature: SurfaceFeature {
        switch self {
        case .nasality: .nasality
        case .primaryPlaces: .primaryPlaces
        case .quantity: .quantity
        }
    }

    var isConcrete: Bool {
        switch self {
        case .nasality(.unspecified), .quantity(.unmarked): false
        case let .primaryPlaces(places): !places.isEmpty
        default: true
        }
    }

    var sortKey: [String] {
        switch self {
        case let .nasality(value): [feature.rawValue, value.rawValue]
        case let .primaryPlaces(values): [feature.rawValue] + values.map(\.rawValue).sorted()
        case let .quantity(value): [feature.rawValue, value.rawValue]
        }
    }
}

private extension SurfaceFeatureValue {
    enum CodingKeys: String, CodingKey {
        case kind, value
    }
}
