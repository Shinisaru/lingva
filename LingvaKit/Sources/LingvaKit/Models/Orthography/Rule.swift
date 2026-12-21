public extension Orthography {
    struct Rule: LngUnit {
        public let phonemeID: String
        public let position: Orthography.Position
        public let spellings: [Orthography.Form]

        public init(phonemeID: String, position: Orthography.Position, spellings: [Orthography.Form]) {
            self.phonemeID = phonemeID
            self.position = position
            self.spellings = spellings
        }
    }
}

public extension Orthography.Rule {
    var id: String { "\(phonemeID).\(position.rawValue)" }
}
