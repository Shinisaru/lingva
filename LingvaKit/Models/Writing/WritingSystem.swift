/// Authored written units and spellings, in logical storage order.
public struct WritingSystem: Equatable, Identifiable, Sendable {
    public enum Direction: Equatable, Sendable {
        case leftToRight
        case rightToLeft
    }

    public struct Spelling: Equatable, Identifiable, Sendable {
        public let id: String
        public let text: String
        /// Local unit IDs in logical order. Repeated IDs represent distinct occurrences.
        public let unitIDs: [String]?

        public init(id: String, text: String, unitIDs: [String]? = nil) {
            self.id = id
            self.text = text
            self.unitIDs = unitIDs
        }
    }

    public struct Unit: Equatable, Identifiable, Sendable {
        public let id: String
        /// May contain several Unicode scalars or characters, or a combining mark alone.
        public let text: String

        public init(id: String, text: String) {
            self.id = id
            self.text = text
        }
    }

    /// Display direction. It does not change the stored text or unit order.
    public let direction: Direction?
    public let id: String
    public let spellings: [Spelling]
    public let units: [Unit]

    public init(id: String, direction: Direction? = nil, units: [Unit] = [], spellings: [Spelling] = []) {
        self.direction = direction
        self.id = id
        self.spellings = spellings
        self.units = units
    }
}
