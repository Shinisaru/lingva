/// An explicit predicate sense and the authored participant roles of one event.
public struct EventMeaning: Equatable, Sendable {
    public struct Binding: Equatable, Sendable {
        public let eventID: String
        public let predicate: Predicate

        public init(eventID: String, predicate: Predicate) {
            self.eventID = eventID
            self.predicate = predicate
        }
    }

    /// The caller's choice of a sense for the event's predicate.
    public enum Predicate: Equatable, Sendable {
        /// Selects an E01 use in the event's clause.
        case expression(useID: String)
        /// Selects a sense of the lexical entry on the clause's predicate word.
        case word(wordID: String, senseID: String)
    }

    public enum ResolvedPredicate: Equatable, Sendable {
        case expression(MultiwordExpression.ResolvedUse)
        case word(word: PreparedGrammaticalReading.Word, sense: WordEntry.Sense)
    }

    public struct ResolvedRole: Equatable, Sendable {
        /// Nil preserves a role without an explicit argument link.
        public let argument: ClauseReading.Argument?
        public let participant: ClauseReading.Participant
        public let role: ClauseReading.Role

        public init(role: ClauseReading.Role, participant: ClauseReading.Participant, argument: ClauseReading.Argument? = nil) {
            self.argument = argument
            self.participant = participant
            self.role = role
        }
    }

    public let binding: Binding
    public let clause: ClauseReading.Clause
    public let event: ClauseReading.Event
    public let predicate: ResolvedPredicate
    public let roles: [ResolvedRole]

    public init(
        binding: Binding, clause: ClauseReading.Clause, event: ClauseReading.Event,
        predicate: ResolvedPredicate, roles: [ResolvedRole]
    ) {
        self.binding = binding
        self.clause = clause
        self.event = event
        self.predicate = predicate
        self.roles = roles
    }
}
