public struct SourceSnapshot: Codable, Equatable, Sendable {
    public let creationOrdinal: UInt64
    public let id: SourceID
    public let lineages: [Lineage]
    public let specification: SourceSpec
    public let variant: UInt64

    public init(creationOrdinal: UInt64, id: SourceID, lineages: [Lineage], specification: SourceSpec, variant: UInt64) throws {
        if creationOrdinal == 0 { throw GenerationError.invalid("creationOrdinal", "Ordinals start at one.") }
        if lineages.count > GenerationLimits.lineagesPerSource ||
            lineages.contains(where: { $0.source != id }) ||
            Set(lineages.map(\.id)).count != lineages.count || Set(lineages.map(\.slot)).count != lineages.count {
            throw GenerationError.invalid("lineages", "Check the count, owner and uniqueness of IDs and slots.")
        }
        self.creationOrdinal = creationOrdinal
        self.id = id
        self.lineages = lineages
        self.specification = specification
        self.variant = variant
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            creationOrdinal: fields.decode(UInt64.self, forKey: .creationOrdinal),
            id: fields.decode(SourceID.self, forKey: .id),
            lineages: fields.decode([Lineage].self, forKey: .lineages),
            specification: fields.decode(SourceSpec.self, forKey: .specification),
            variant: fields.decode(UInt64.self, forKey: .variant)
        )
    }
}

public struct Lineage: Codable, Equatable, Sendable {
    public let hasManualEdits: Bool
    public let id: LineageID
    public let isProtected: Bool
    public let kind: LineageKind
    public let label: String
    public let origin: LineageOrigin
    public let slot: UInt64
    public let source: SourceID

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            hasManualEdits: fields.decode(Bool.self, forKey: .hasManualEdits),
            id: fields.decode(LineageID.self, forKey: .id),
            isProtected: fields.decode(Bool.self, forKey: .isProtected),
            kind: fields.decode(LineageKind.self, forKey: .kind),
            label: fields.decode(String.self, forKey: .label),
            origin: fields.decode(LineageOrigin.self, forKey: .origin),
            slot: fields.decode(UInt64.self, forKey: .slot),
            source: fields.decode(SourceID.self, forKey: .source)
        )
    }

    public init(
        hasManualEdits: Bool, id: LineageID, isProtected: Bool, kind: LineageKind,
        label: String, origin: LineageOrigin, slot: UInt64, source: SourceID
    ) throws {
        try GenerationError.checkLabel(label, field: "label")
        if !(1...UInt64(GenerationLimits.lineagesPerSource)).contains(slot) {
            throw GenerationError.invalid("slot", "A slot must be in 1...256.")
        }
        self.hasManualEdits = hasManualEdits
        self.id = id
        self.isProtected = isProtected
        self.kind = kind
        self.label = label
        self.origin = origin
        self.slot = slot
        self.source = source
    }
}

public enum LineageKind: String, Codable, Sendable { case family, isolate }
public enum LineageOrigin: String, Codable, Sendable { case generated, authored }
