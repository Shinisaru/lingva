public struct Phone: Codable, Equatable, Identifiable {
    public let id: String

    public init(_ id: String) {
        self.id = id
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        self.init(try fields.decode(String.self, forKey: .id))
    }
}
