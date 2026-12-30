/// Authored syntax and event structure over one supplied grammatical reading.
public struct ClauseReading: Equatable, Sendable {
    public struct Argument: Equatable, Identifiable, Sendable {
        public enum Realization: Equatable, Sendable {
            case overt(Member)
            case unexpressed
            case unknown
        }

        public let features: [String: PreparedGrammaticalReading.Feature.Value]
        public let id: String
        public let realization: Realization
        public let relationID: String

        public init(id: String, relationID: String, realization: Realization,
                    features: [String: PreparedGrammaticalReading.Feature.Value] = [:]) {
            self.features = features
            self.id = id
            self.realization = realization
            self.relationID = relationID
        }
    }

    public struct Clause: Equatable, Identifiable, Sendable {
        public let arguments: [Argument]
        /// A partial list can omit arguments, including additional candidates of a listed relation.
        public let argumentsComplete: Bool
        public let constructionID: String?
        public let id: String
        public let phraseID: String?
        public let predicateWordID: String

        public init(id: String, predicateWordID: String, phraseID: String? = nil, constructionID: String? = nil,
                    arguments: [Argument] = [], argumentsComplete: Bool = false) {
            self.arguments = arguments
            self.argumentsComplete = argumentsComplete
            self.constructionID = constructionID
            self.id = id
            self.phraseID = phraseID
            self.predicateWordID = predicateWordID
        }
    }

    public struct ConstructionSelection: Equatable, Sendable {
        public let assignment: ClauseStructure.ConstructionAssignment
        public let patternID: String

        public init(patternID: String, assignment: ClauseStructure.ConstructionAssignment) {
            self.assignment = assignment
            self.patternID = patternID
        }
    }

    public struct Event: Equatable, Identifiable, Sendable {
        public let clauseID: String
        public let id: String
        public let roles: [Role]

        public init(id: String, clauseID: String, roles: [Role]) {
            self.clauseID = clauseID
            self.id = id
            self.roles = roles
        }
    }

    public enum Member: Hashable, Sendable {
        case phrase(String)
        case word(String)
    }

    public struct Participant: Equatable, Identifiable, Sendable {
        public let id: String
        public let label: String?

        public init(id: String, label: String? = nil) {
            self.id = id
            self.label = label
        }
    }

    public struct Phrase: Equatable, Identifiable, Sendable {
        public let headWordID: String?
        public let id: String
        /// Structural members. Surface order belongs to the reading.
        public let members: [Member]

        public init(id: String, members: [Member], headWordID: String? = nil) {
            self.headWordID = headWordID
            self.id = id
            self.members = members
        }
    }

    public struct ResolvedMeanings: Equatable, Sendable {
        public let eventMeanings: [EventMeaning]
        public let expressionUses: [MultiwordExpression.ResolvedUse]

        public init(expressionUses: [MultiwordExpression.ResolvedUse], eventMeanings: [EventMeaning]) {
            self.eventMeanings = eventMeanings
            self.expressionUses = expressionUses
        }
    }

    public struct Role: Equatable, Sendable {
        /// When supplied, this addresses an argument local to the event's clause.
        public let argumentID: String?
        public let participantID: String
        public let roleID: String

        public init(roleID: String, participantID: String, argumentID: String? = nil) {
            self.argumentID = argumentID
            self.participantID = participantID
            self.roleID = roleID
        }
    }

    public let clauses: [Clause]
    public let constructionSelections: [ConstructionSelection]
    public let eventBindings: [EventMeaning.Binding]
    public let events: [Event]
    public let expressionUses: [MultiwordExpression.Use]
    public let grammarReading: PreparedGrammaticalReading
    public let participants: [Participant]
    public let phrases: [Phrase]
    public let scopeBindings: [MeaningScope.Binding]
    public let speechActs: [SpeechAct.Assignment]
    public let usageSelections: [UsageRestriction.Selection]
    /// Overt grammatical word occurrence IDs in surface order, when known.
    public let wordOrder: [String]?

    public init(grammarReading: PreparedGrammaticalReading, clauses: [Clause], phrases: [Phrase] = [], events: [Event] = [],
                participants: [Participant] = [], wordOrder: [String]? = nil) {
        self.init(grammarReading: grammarReading, clauses: clauses, phrases: phrases, events: events,
                  participants: participants, wordOrder: wordOrder, constructionSelections: [], expressionUses: [], eventBindings: [],
                  scopeBindings: [], speechActs: [], usageSelections: [])
    }

    private init(
        grammarReading: PreparedGrammaticalReading, clauses: [Clause], phrases: [Phrase], events: [Event],
        participants: [Participant], wordOrder: [String]?, constructionSelections: [ConstructionSelection],
        expressionUses: [MultiwordExpression.Use], eventBindings: [EventMeaning.Binding],
        scopeBindings: [MeaningScope.Binding], speechActs: [SpeechAct.Assignment], usageSelections: [UsageRestriction.Selection]
    ) {
        self.clauses = clauses
        self.constructionSelections = constructionSelections
        self.eventBindings = eventBindings
        self.events = events
        self.expressionUses = expressionUses
        self.grammarReading = grammarReading
        self.participants = participants
        self.phrases = phrases
        self.scopeBindings = scopeBindings
        self.speechActs = speechActs
        self.usageSelections = usageSelections
        self.wordOrder = wordOrder
    }
}

public extension ClauseReading {
    /// Attaches explicit pattern selections to this interpretation. A language description validates the selections.
    static func withConstructionSelections(
        grammarReading: PreparedGrammaticalReading, clauses: [Clause], phrases: [Phrase] = [], events: [Event] = [],
        participants: [Participant] = [], wordOrder: [String]? = nil, constructionSelections: [ConstructionSelection]
    ) -> Self {
        Self(grammarReading: grammarReading, clauses: clauses, phrases: phrases, events: events,
             participants: participants, wordOrder: wordOrder, constructionSelections: constructionSelections,
             expressionUses: [], eventBindings: [], scopeBindings: [], speechActs: [], usageSelections: [])
    }

    /// Attaches explicit meaning selections to this interpretation. A language description validates the selections.
    func withMeaningSelections(
        expressionUses: [MultiwordExpression.Use] = [], eventBindings: [EventMeaning.Binding] = []
    ) -> Self {
        Self(grammarReading: grammarReading, clauses: clauses, phrases: phrases, events: events,
             participants: participants, wordOrder: wordOrder, constructionSelections: constructionSelections,
             expressionUses: expressionUses, eventBindings: eventBindings, scopeBindings: scopeBindings, speechActs: speechActs,
             usageSelections: usageSelections)
    }

    /// Attaches explicit scope and primary acts to this interpretation. A language description validates the selections.
    func withScopeAndActs(scopeBindings: [MeaningScope.Binding] = [], speechActs: [SpeechAct.Assignment] = []) -> Self {
        Self(grammarReading: grammarReading, clauses: clauses, phrases: phrases, events: events,
             participants: participants, wordOrder: wordOrder, constructionSelections: constructionSelections,
             expressionUses: expressionUses, eventBindings: eventBindings, scopeBindings: scopeBindings, speechActs: speechActs,
             usageSelections: usageSelections)
    }

    /// Attaches explicit usage selections to this interpretation. A language description validates the selections.
    func withUsageSelections(_ selections: [UsageRestriction.Selection]) -> Self {
        Self(grammarReading: grammarReading, clauses: clauses, phrases: phrases, events: events,
             participants: participants, wordOrder: wordOrder, constructionSelections: constructionSelections,
             expressionUses: expressionUses, eventBindings: eventBindings, scopeBindings: scopeBindings, speechActs: speechActs,
             usageSelections: selections)
    }
}
