public struct SourceSpec: Codable, Equatable, Sendable {
    public let counts: RootCounts
    public let name: String?

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            name: fields.decodeIfPresent(String.self, forKey: .name),
            counts: fields.decodeIfPresent(RootCounts.self, forKey: .counts) ?? .automatic(breadth: 0)
        )
    }

    public init(name: String? = nil, counts: RootCounts = .automatic(breadth: 0)) throws {
        if let name { try GenerationError.checkLabel(name, field: "name") }
        try counts.validate()
        self.counts = counts
        self.name = name
    }
}

public enum RootCounts: Codable, Equatable, Sendable {
    case automatic(breadth: Int)
    case exact(families: Int, isolates: Int)

    public func validate() throws {
        switch self {
        case .automatic(let breadth):
            if !(0...100).contains(breadth) {
                throw GenerationError.invalid("breadth", "Breadth must be in 0...100.")
            }
        case .exact(let families, let isolates):
            let limit = GenerationLimits.lineagesPerSource
            if families < 0 || isolates < 0 || families > limit || isolates > limit - families || families + isolates == 0 {
                throw GenerationError.invalid("counts", "Use nonnegative counts totalling 1...\(limit).")
            }
        }
    }
}
