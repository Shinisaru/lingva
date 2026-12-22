public struct Phone: Codable, Equatable, Identifiable {
    public let id: String

    public init(_ id: String) {
        self.id = id
    }
}
