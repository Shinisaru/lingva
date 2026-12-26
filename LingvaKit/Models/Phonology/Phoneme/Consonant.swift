public struct Consonant: Codable, Equatable, Sendable {
    public enum AirstreamMechanism: String, Codable, Sendable {
        case pulmonicEgressive, pulmonicIngressive, glottalicEgressive, glottalicIngressive, lingualIngressive
    }

    public enum Aspiration: String, Codable, Sendable {
        /// The inventory analysis leaves aspiration unspecified for this phoneme.
        case unspecified
        case unaspirated, preaspirated, postaspirated, preAndPostaspirated
    }

    /// An articulatory event whose timing can be specified within this segment.
    public enum Gesture: String, Codable, CodingKey, Hashable, Sendable {
        case glottalConstriction, nasalAirflow, oralClosure
    }

    public enum MannerOfArticulation: String, Codable, Sendable {
        /// Full closure. A nasal stop also has nasal airflow on the enclosing phoneme.
        case stop
        case fricative, affricate, approximant, trill, tapOrFlap
        case lateralFricative, lateralAffricate, lateralApproximant, lateralFlap
    }

    public enum PlaceOfArticulation: String, Codable, Hashable, Sendable {
        case bilabial, labiodental, linguolabial, dental, alveolar, postalveolar
        case retroflex, alveolopalatal, palatal, velar, uvular, pharyngeal, epiglottal, glottal
    }

    public enum SecondaryArticulation: String, Codable, Hashable, Sendable {
        case labialization, palatalization, velarization, pharyngealization
    }

    public enum Test: Codable, Hashable, Sendable {
        case airstream(AirstreamMechanism)
        case aspiration(Aspiration)
        case gestureTiming(Gesture, Timing)
        case manner(MannerOfArticulation)
        case primaryPlace(PlaceOfArticulation)
        case secondaryArticulation(SecondaryArticulation)
    }

    /// Initial and final describe intervals confined to the respective edge of the segment.
    public enum Timing: String, Codable, Sendable {
        case initial, final, throughout
    }

    public let airstream: AirstreamMechanism
    public let aspiration: Aspiration
    /// Each entry is an independent timing assertion. Omitted gestures have unknown timing.
    public let gestureTiming: [Gesture: Timing]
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
        self.init(
            manner: manner, primaryPlace: primaryPlace, additionalPrimaryPlaces: additionalPrimaryPlaces,
            secondaryArticulations: secondaryArticulations, airstream: airstream, aspiration: aspiration, gestureTiming: [:]
        )
    }

    public init(
        manner: MannerOfArticulation,
        primaryPlace: PlaceOfArticulation,
        additionalPrimaryPlaces: Set<PlaceOfArticulation> = [],
        secondaryArticulations: Set<SecondaryArticulation> = [],
        airstream: AirstreamMechanism,
        aspiration: Aspiration,
        gestureTiming: [Gesture: Timing]
    ) {
        self.manner = manner
        self.primaryPlaces = additionalPrimaryPlaces.union([primaryPlace])
        self.secondaryArticulations = secondaryArticulations
        self.airstream = airstream
        self.aspiration = aspiration
        self.gestureTiming = gestureTiming
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        manner = try fields.decode(MannerOfArticulation.self, forKey: .manner)
        primaryPlaces = try fields.decodeUniqueSet(of: PlaceOfArticulation.self, forKey: .primaryPlaces)
        if primaryPlaces.isEmpty {
            throw DecodingError.dataCorruptedError(
                forKey: .primaryPlaces, in: fields, debugDescription: "a consonant must have at least one primary place"
            )
        }
        secondaryArticulations = try fields.decodeUniqueSet(of: SecondaryArticulation.self, forKey: .secondaryArticulations)
        airstream = try fields.decode(AirstreamMechanism.self, forKey: .airstream)
        aspiration = try fields.decode(Aspiration.self, forKey: .aspiration)
        if aspiration == .unspecified, let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 4 {
            throw DecodingError.dataCorruptedError(
                forKey: .aspiration, in: fields, debugDescription: "unspecified aspiration requires configuration schema version 4 or later"
            )
        }
        if fields.contains(.gestureTiming) {
            if let version = decoder.userInfo[.languageConfigurationVersion] as? Int, version < 10 {
                throw DecodingError.dataCorruptedError(
                    forKey: .gestureTiming, in: fields, debugDescription: "gestureTiming requires configuration schema version 10 or later"
                )
            }
            let gestures = try fields.superDecoder(forKey: .gestureTiming).strictContainer(keyedBy: Gesture.self)
            if gestures.allKeys.isEmpty {
                throw DecodingError.dataCorruptedError(
                    forKey: .gestureTiming, in: fields, debugDescription: "gestureTiming must contain at least one gesture"
                )
            }
            gestureTiming = try gestures.allKeys.reduce(into: [:]) { timing, gesture in
                timing[gesture] = try gestures.decode(Timing.self, forKey: gesture)
            }
        } else {
            gestureTiming = [:]
        }
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(manner, forKey: .manner)
        try fields.encode(primaryPlaces.sorted { $0.rawValue < $1.rawValue }, forKey: .primaryPlaces)
        try fields.encode(secondaryArticulations.sorted { $0.rawValue < $1.rawValue }, forKey: .secondaryArticulations)
        try fields.encode(airstream, forKey: .airstream)
        try fields.encode(aspiration, forKey: .aspiration)
        if !gestureTiming.isEmpty {
            var gestures = fields.nestedContainer(keyedBy: Gesture.self, forKey: .gestureTiming)
            try gestureTiming.forEach { gesture, timing in
                try gestures.encode(timing, forKey: gesture)
            }
        }
    }
}

private extension Consonant {
    enum CodingKeys: String, CodingKey {
        case airstream, aspiration, gestureTiming, manner, primaryPlaces, secondaryArticulations
    }
}
