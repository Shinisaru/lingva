/// The number of moras each nucleus occurrence contributes and the coda IDs that contribute one each.
public struct MoraicAnalysis: Codable, Equatable {
    struct KnownPrefix {
        var count = 0
        var nextRimeOffset = 0
    }

    private enum CodingKeys: String, CodingKey {
        case moraicCodas, nucleusMoras
    }

    public let moraicCodas: Set<Phoneme.ID>
    public let nucleusMoras: [Phoneme.ID: MoraCount]

    public init(nucleusMoras: [Phoneme.ID: MoraCount], moraicCodas: Set<Phoneme.ID>) {
        self.moraicCodas = moraicCodas
        self.nucleusMoras = nucleusMoras
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, inventory: nil)
    }

    init(from decoder: Decoder, inventory: [Phoneme.ID: Phoneme]?) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        nucleusMoras = try fields.decode([Phoneme.ID: MoraCount].self, forKey: .nucleusMoras)
        if let inventory, let id = nucleusMoras.keys.filter({ inventory[$0] == nil }).min() {
            throw DecodingError.dataCorrupted(.init(
                codingPath: fields.codingPath + [CodingKeys.nucleusMoras, FieldName(stringValue: id)],
                debugDescription: ProsodyError.unknownMoraicPhoneme(id: id).localizedDescription
            ))
        }
        moraicCodas = try fields.decodeUniqueSet(of: Phoneme.ID.self, forKey: .moraicCodas) { item in
            let id = try Phoneme.ID(from: item)
            if let inventory, inventory[id] == nil {
                throw DecodingError.dataCorrupted(.init(
                    codingPath: item.codingPath, debugDescription: ProsodyError.unknownMoraicPhoneme(id: id).localizedDescription
                ))
            }
            return id
        }
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(moraicCodas.sorted(), forKey: .moraicCodas)
        try fields.encode(nucleusMoras, forKey: .nucleusMoras)
    }

    /// Counts a single occurrence, addressed in nucleus-then-coda order.
    func contribution(
        in syllable: Syllable, at syllableIndex: Int, rimeOffset: Int
    ) throws(ProsodyError) -> (constituent: Syllable.Constituent, position: Int, count: Int) {
        if rimeOffset < syllable.nucleus.count {
            let id = syllable.nucleus[rimeOffset]
            guard let count = nucleusMoras[id] else {
                throw .missingMoraCount(phonemeID: id, syllableIndex: syllableIndex, position: rimeOffset)
            }
            return (.nucleus, rimeOffset, count.rawValue)
        }
        let position = rimeOffset - syllable.nucleus.count
        return (.coda, position, moraicCodas.contains(syllable.coda[position]) ? 1 : 0)
    }

    func validate(in inventory: [Phoneme.ID: Phoneme]) throws {
        if let id = moraicCodas.union(nucleusMoras.keys).sorted().first(where: { inventory[$0] == nil }) {
            throw ProsodyError.unknownMoraicPhoneme(id: id)
        }
    }
}

/// A derived mora points to the segment occurrence that supports it.
public struct Mora: Equatable {
    public let address: MoraAddress
    public let constituent: Syllable.Constituent
    public let position: Int

    public init(address: MoraAddress, constituent: Syllable.Constituent, position: Int) {
        self.address = address
        self.constituent = constituent
        self.position = position
    }
}

/// Both indices are zero-based. The mora index starts again at the beginning of each syllable.
public struct MoraAddress: Hashable, Sendable {
    public let moraIndex: Int
    public let syllableIndex: Int

    public init(syllableIndex: Int, moraIndex: Int) {
        self.moraIndex = moraIndex
        self.syllableIndex = syllableIndex
    }
}

public enum MoraCount: Int, Codable {
    case one = 1, two, three
}

extension MoraicAnalysis.KnownPrefix {
    /// Resolve only the material needed to establish this occurrence.
    mutating func contains(_ address: MoraAddress, in syllable: Syllable, analysis: MoraicAnalysis) throws(ProsodyError) -> Bool {
        let end = syllable.nucleus.count + syllable.coda.count
        while count <= address.moraIndex && nextRimeOffset < end {
            let bearer = try analysis.contribution(in: syllable, at: address.syllableIndex, rimeOffset: nextRimeOffset)
            count += bearer.count
            nextRimeOffset += 1
        }
        return address.moraIndex < count
    }
}
