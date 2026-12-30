/// An event with the scope supplied for it in one detailed reading.
public struct MeaningScope: Equatable, Sendable {
    /// One complete analysis. The root and each operand refer to this analysis's operators or the bound event.
    public struct Analysis: Equatable, Sendable {
        public let operators: [Operator]
        public let root: Operand

        public init(root: Operand, operators: [Operator] = []) {
            self.operators = operators
            self.root = root
        }
    }

    /// The caller's scope evidence for one explicitly bound event.
    public struct Binding: Equatable, Sendable {
        public let eventID: String
        public let scope: Selection

        public init(eventID: String, scope: Selection) {
            self.eventID = eventID
            self.scope = scope
        }
    }

    public enum Kind: Equatable, Sendable {
        case negation
        case obligation
    }

    public enum Operand: Equatable, Sendable {
        case event(String)
        case operation(String)
    }

    public struct Operator: Equatable, Sendable {
        public let id: String
        public let kind: Kind
        /// A missing operand is invalid in an explicit analysis.
        public let operand: Operand?

        public init(id: String, kind: Kind, operand: Operand?) {
            self.id = id
            self.kind = kind
            self.operand = operand
        }
    }

    public enum Selection: Equatable, Sendable {
        /// One or more caller-supplied analyses, kept in their supplied order.
        case analyses([Analysis])
        case unspecified
    }

    public let event: EventMeaning
    public let scope: Selection

    public init(event: EventMeaning, scope: Selection) {
        self.event = event
        self.scope = scope
    }
}
