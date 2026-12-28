/// A reusable entry in one variety. Its sense and form IDs are local to the entry.
public struct WordEntry: Equatable, Identifiable, Sendable {
    public struct Sense: Equatable, Identifiable, Sendable {
        public let gloss: String
        public let id: String

        public init(id: String, gloss: String) {
            self.gloss = gloss
            self.id = id
        }
    }

    public let forms: [WordForm]
    public let id: String
    public let senses: [Sense]

    public init(id: String, senses: [Sense], forms: [WordForm]) {
        self.forms = forms
        self.id = id
        self.senses = senses
    }
}
