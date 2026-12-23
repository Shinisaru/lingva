public struct Consonant: Codable, Equatable {
    public enum AirstreamMechanism: String, Codable {
        case pulmonicEgressive, pulmonicIngressive, glottalicEgressive, glottalicIngressive, lingualIngressive
    }

    public enum Aspiration: String, Codable {
        case unaspirated, preaspirated, postaspirated, preAndPostaspirated
    }

    public enum MannerOfArticulation: String, Codable {
        /// Full closure. A nasal stop also has nasal airflow on the enclosing phoneme.
        case stop
        case fricative, affricate, approximant, trill, tapOrFlap
        case lateralFricative, lateralAffricate, lateralApproximant, lateralFlap
    }

    public enum PlaceOfArticulation: String, Codable, Hashable {
        case bilabial, labiodental, linguolabial, dental, alveolar, postalveolar
        case retroflex, alveolopalatal, palatal, velar, uvular, pharyngeal, epiglottal, glottal
    }

    public enum SecondaryArticulation: String, Codable, Hashable {
        case labialization, palatalization, velarization, pharyngealization
    }

    public let airstream: AirstreamMechanism
    public let aspiration: Aspiration
    public let manner: MannerOfArticulation
    /// Places at which the primary constrictions occur simultaneously.
    public let primaryPlaces: Set<PlaceOfArticulation>
    public let secondaryArticulations: Set<SecondaryArticulation>

    public init(
        manner: MannerOfArticulation,
        primaryPlace: PlaceOfArticulation,
        additionalPrimaryPlaces: Set<PlaceOfArticulation> = [],
        secondaryArticulations: Set<SecondaryArticulation> = [],
        airstream: AirstreamMechanism,
        aspiration: Aspiration
    ) {
        self.manner = manner
        self.primaryPlaces = additionalPrimaryPlaces.union([primaryPlace])
        self.secondaryArticulations = secondaryArticulations
        self.airstream = airstream
        self.aspiration = aspiration
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        manner = try fields.decode(MannerOfArticulation.self, forKey: .manner)
        primaryPlaces = try Self.decodeSet(PlaceOfArticulation.self, forKey: .primaryPlaces, in: fields)
        guard !primaryPlaces.isEmpty else {
            throw DecodingError.dataCorruptedError(
                forKey: .primaryPlaces, in: fields, debugDescription: "a consonant must have at least one primary place"
            )
        }
        secondaryArticulations = try Self.decodeSet(
            SecondaryArticulation.self, forKey: .secondaryArticulations, in: fields
        )
        airstream = try fields.decode(AirstreamMechanism.self, forKey: .airstream)
        aspiration = try fields.decode(Aspiration.self, forKey: .aspiration)
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(manner, forKey: .manner)
        try fields.encode(primaryPlaces.sorted { $0.rawValue < $1.rawValue }, forKey: .primaryPlaces)
        try fields.encode(secondaryArticulations.sorted { $0.rawValue < $1.rawValue }, forKey: .secondaryArticulations)
        try fields.encode(airstream, forKey: .airstream)
        try fields.encode(aspiration, forKey: .aspiration)
    }
}

private extension Consonant {
    enum CodingKeys: String, CodingKey {
        case manner, primaryPlaces, secondaryArticulations, airstream, aspiration
    }

    static func decodeSet<Element: Decodable & Hashable>(
        _ type: Element.Type, forKey key: CodingKeys, in fields: KeyedDecodingContainer<CodingKeys>
    ) throws -> Set<Element> {
        var entries = try fields.nestedUnkeyedContainer(forKey: key)
        var values: Set<Element> = []
        while !entries.isAtEnd {
            let value = try entries.decode(type)
            guard values.insert(value).inserted else {
                throw DecodingError.dataCorruptedError(
                    forKey: key, in: fields, debugDescription: "duplicate value `\(value)` in \(key.stringValue)"
                )
            }
        }
        return values
    }
}
