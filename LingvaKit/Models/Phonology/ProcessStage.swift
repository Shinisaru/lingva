/// One pass over a complete word. All rules in the pass read the same input.
public struct ProcessStage: Codable, Hashable, Identifiable, Sendable {
    public enum Input: String, Codable, Hashable, Sendable {
        case previousStage, underlying
    }

    private enum CodingKeys: String, CodingKey {
        case id, input
    }

    public let id: String
    public let input: Input

    public init(id: String, input: Input) {
        self.id = id
        self.input = input
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        try self.init(id: fields.decode(String.self, forKey: .id), input: fields.decode(Input.self, forKey: .input))
    }

    func register(in ids: inout Set<ID>) -> String? {
        ids.insert(id).inserted ? nil : "duplicate process stage with id `\(id)`"
    }
}
