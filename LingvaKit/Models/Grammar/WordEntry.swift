/// A reusable entry in one variety. Its sense and form IDs are local to the entry.
public struct WordEntry: Equatable, Identifiable, Sendable {
    public struct ParadigmCell: Equatable, Identifiable, Sendable {
        public enum Availability: Equatable, Sendable {
            case available
            case unavailable
        }

        public let availability: Availability
        public let formIDs: [String]
        public let id: String
        public let values: [String: String]

        public init(id: String, values: [String: String], formIDs: [String] = [], availability: Availability = .available) {
            self.availability = availability
            self.formIDs = formIDs
            self.id = id
            self.values = values
        }
    }

    public enum ParadigmFormState: Equatable, Sendable {
        case knownForms([String])
        case unavailable
        case unknownForm
        case unrecorded
    }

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
    public let paradigm: [ParadigmCell]?
    public let senses: [Sense]

    public init(id: String, senses: [Sense], forms: [WordForm]) {
        self.init(id: id, senses: senses, forms: forms, paradigm: nil)
    }

    private init(id: String, senses: [Sense], forms: [WordForm], paradigm: [ParadigmCell]?) {
        self.forms = forms
        self.id = id
        self.paradigm = paradigm
        self.senses = senses
    }
}

public extension WordEntry {
    static func withParadigm(id: String, senses: [Sense], forms: [WordForm], cells: [ParadigmCell]) -> Self {
        Self(id: id, senses: senses, forms: forms, paradigm: cells)
    }

    /// Looks up an exact recorded bundle. Silence about a bundle leaves it unrecorded.
    func formState(for values: [String: String]) -> ParadigmFormState {
        guard let cell = paradigm?.first(where: { $0.values == values }) else { return .unrecorded }
        if cell.availability == .unavailable { return .unavailable }
        return cell.formIDs.isEmpty ? .unknownForm : .knownForms(cell.formIDs)
    }
}
