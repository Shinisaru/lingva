public struct GenerationIdentifier<Domain>: Hashable, Codable, Sendable {
    public let rawValue: String

    public init(from decoder: any Decoder) throws {
        try self.init(rawValue: decoder.singleValueContainer().decode(String.self))
    }

    public init(rawValue: String) throws {
        if rawValue.isEmpty || rawValue.utf8.count > 256 || !rawValue.utf8.allSatisfy(Self.accepts) {
            throw GenerationError.invalid("id", "Expected a 1–256 byte identifier using ASCII letters, digits or -_.:")
        }
        self.rawValue = rawValue
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    private static func accepts(_ byte: UInt8) -> Bool {
        switch byte {
        case 45, 46, 48...58, 65...90, 95, 97...122: true
        default: false
        }
    }
}

public enum ChangeIDDomain {}
public typealias ChangeID = GenerationIdentifier<ChangeIDDomain>

public enum LineageIDDomain {}
public typealias LineageID = GenerationIdentifier<LineageIDDomain>

public enum ProjectIDDomain {}
public typealias ProjectID = GenerationIdentifier<ProjectIDDomain>

public enum ReviewIDDomain {}
public typealias ReviewID = GenerationIdentifier<ReviewIDDomain>

public enum ReviewTokenDomain {}
public typealias ReviewToken = GenerationIdentifier<ReviewTokenDomain>

public enum SourceIDDomain {}
public typealias SourceID = GenerationIdentifier<SourceIDDomain>

public enum StageIDDomain {}
public typealias StageID = GenerationIdentifier<StageIDDomain>

public enum TargetIDDomain {}
public typealias TargetID = GenerationIdentifier<TargetIDDomain>
