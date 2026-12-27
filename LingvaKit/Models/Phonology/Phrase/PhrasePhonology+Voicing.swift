public extension PhrasePhonology {
    /// Copies the first onset phone's voicing to the last coda phone at an open word juncture.
    struct VoicingAssimilation: Codable, Equatable, Sendable {
        /// The two authored transcriptions of one target, differing only in voicing.
        public struct Pair: Codable, Equatable, Sendable {
            public let voiced: Phone
            public let voiceless: Phone

            public init(voiced: Phone, voiceless: Phone) {
                self.voiced = voiced
                self.voiceless = voiceless
            }
        }

        public let pairs: [Pair]
        /// Donors with unspecified voicing may license either member of a target pair.
        public let unspecifiedDonors: Set<Phone>
        public let voicedDonors: Set<Phone>
        public let voicelessDonors: Set<Phone>

        public init(
            pairs: [Pair], voicedDonors: Set<Phone>, voicelessDonors: Set<Phone>, unspecifiedDonors: Set<Phone> = []
        ) throws {
            let donors: [(CodingKeys, [Phone])] = [
                (.voicedDonors, voicedDonors.sorted { $0.id < $1.id }),
                (.voicelessDonors, voicelessDonors.sorted { $0.id < $1.id }),
                (.unspecifiedDonors, unspecifiedDonors.sorted { $0.id < $1.id })
            ]
            if let issue = Self.validationIssue(pairs: pairs, donors: donors) {
                throw LanguageConfigurationError.invalidField(
                    languageID: nil, path: issue.path.map { $0.intValue.map(String.init) ?? $0.stringValue }, reason: issue.reason
                )
            }
            self.pairs = pairs
            self.unspecifiedDonors = unspecifiedDonors
            self.voicedDonors = voicedDonors
            self.voicelessDonors = voicelessDonors
        }
    }
}

public extension PhrasePhonology.VoicingAssimilation {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let pairs = try fields.decode([Pair].self, forKey: .pairs)
        let voicedDonors = try fields.decode([Phone].self, forKey: .voicedDonors)
        let voicelessDonors = try fields.decode([Phone].self, forKey: .voicelessDonors)
        let unspecifiedDonors = try fields.decode([Phone].self, forKey: .unspecifiedDonors)
        let donors: [(CodingKeys, [Phone])] = [
            (.voicedDonors, voicedDonors), (.voicelessDonors, voicelessDonors), (.unspecifiedDonors, unspecifiedDonors)
        ]
        if let issue = Self.validationIssue(pairs: pairs, donors: donors) {
            throw DecodingError.dataCorrupted(.init(codingPath: fields.codingPath + issue.path, debugDescription: issue.reason))
        }
        self.pairs = pairs
        self.unspecifiedDonors = Set(unspecifiedDonors)
        self.voicedDonors = Set(voicedDonors)
        self.voicelessDonors = Set(voicelessDonors)
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(pairs, forKey: .pairs)
        try fields.encode(unspecifiedDonors.sorted { $0.id < $1.id }, forKey: .unspecifiedDonors)
        try fields.encode(voicedDonors.sorted { $0.id < $1.id }, forKey: .voicedDonors)
        try fields.encode(voicelessDonors.sorted { $0.id < $1.id }, forKey: .voicelessDonors)
    }
}

public extension PhrasePhonology.VoicingAssimilation.Pair {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: VoicingPairField.self)
        try self.init(voiced: fields.decode(Phone.self, forKey: .voiced), voiceless: fields.decode(Phone.self, forKey: .voiceless))
    }
}

private enum VoicingPairField: String, CodingKey {
    case voiced, voiceless
}

private extension PhrasePhonology.VoicingAssimilation {
    enum CodingKeys: String, CodingKey {
        case pairs, unspecifiedDonors, voicedDonors, voicelessDonors
    }

    static func validationIssue(
        pairs: [Pair], donors: [(CodingKeys, [Phone])]
    ) -> (path: [CodingKey], reason: String)? {
        if pairs.isEmpty { return ([CodingKeys.pairs], "voicing assimilation requires at least one target pair") }
        var pairVoice: [Phone: CodingKeys] = [:]
        let pairRows = pairs.enumerated().flatMap { index, pair -> [(index: Int, field: VoicingPairField, phone: Phone, voice: CodingKeys)] in
            [
                (index, .voiced, pair.voiced, .voicedDonors), (index, .voiceless, pair.voiceless, .voicelessDonors)
            ]
        }
        if let clash = pairRows.first(where: { pairVoice.updateValue($0.voice, forKey: $0.phone) != nil }) {
            return ([CodingKeys.pairs, FieldName(intValue: clash.index), clash.field],
                    "phone `\(clash.phone.id)` already belongs to a voicing pair")
        }

        var seenDonors: Set<Phone> = []
        let donorRows = donors.flatMap { key, phones in
            phones.enumerated().map { index, phone in (key: key, index: index, phone: phone) }
        }
        guard let clash = donorRows.first(where: { row in
            !seenDonors.insert(row.phone).inserted || pairVoice[row.phone].map { $0 != row.key } == true
        }) else { return nil }
        let path: [CodingKey] = [clash.key, FieldName(intValue: clash.index)]
        if let voice = pairVoice[clash.phone], voice != clash.key {
            return (path, "donor voicing for phone `\(clash.phone.id)` conflicts with its target pair")
        }
        return (path, "phone `\(clash.phone.id)` has more than one voicing donor declaration")
    }
}
