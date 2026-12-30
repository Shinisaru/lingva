/// The primary intention, if supplied, and the construction evidence for one clause.
public struct SpeechAct: Equatable, Sendable {
    public struct Assignment: Equatable, Sendable {
        public let clauseID: String
        public let primary: Kind

        public init(clauseID: String, primary: Kind) {
            self.clauseID = clauseID
            self.primary = primary
        }
    }

    /// An authored intention label. Varieties can supply additional labels.
    public struct Kind: Equatable, Hashable, RawRepresentable, Sendable {
        public static let question = Kind(rawValue: "question")
        public static let request = Kind(rawValue: "request")

        public let rawValue: String

        public init(rawValue: String) {
            self.rawValue = rawValue
        }
    }

    public let clause: ClauseReading.Clause
    public let construction: ClauseStructure.SelectedConstructionCheck?
    /// Nil leaves the clause's primary intention unspecified.
    public let primary: Kind?

    public init(clause: ClauseReading.Clause, construction: ClauseStructure.SelectedConstructionCheck?, primary: Kind?) {
        self.clause = clause
        self.construction = construction
        self.primary = primary
    }
}

public extension SpeechAct {
    /// The form authored on the selected construction assignment, when supplied.
    var form: ClauseStructure.ClauseForm? {
        construction?.selection.assignment.form
    }
}
