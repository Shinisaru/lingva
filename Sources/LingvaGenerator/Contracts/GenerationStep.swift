public struct GenerationStep: Codable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey { case path }

    public let id: String
    public let inputGuide: String
    public let path: String
    public let title: String

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(path: fields.decode(String.self, forKey: .path))
    }

    public init(path: String) throws {
        guard path == "1" else {
            let code = path == "6.1.6" ? "deferredStep" : Self.planned.contains(path) ? "futureStep" : "unknownStep"
            throw GenerationError(
                code, operation: "run", path: ["step"], reason: "Step \(path) is unavailable.",
                action: "Use lingva list to see available operations."
            )
        }
        self = Self.families
    }

    private init() {
        id = "taxonomy.families"
        inputGuide = "Optional sourceID, counts for that source, and positive decimal variant. Defaults to all sources and current variants."
        path = "1"
        title = "Families and isolates"
    }

    private static let families = Self()
    private static let planned: Set<String> = [
        "2", "3", "4", "5", "6", "6.1", "6.1.1", "6.1.2", "6.1.3", "6.1.4", "6.1.5",
        "6.1.7", "6.1.8", "6.1.9", "6.1.10", "6.2", "6.3", "6.4", "6.5", "6.6", "6.7", "6.8",
        "7", "7.1", "7.2", "7.3", "7.4", "7.5", "7.6", "7.7", "7.8", "7.9",
        "8", "8.1", "8.2", "8.3", "8.4", "8.5"
    ]

    public static var all: [Self] { [families] }
}
