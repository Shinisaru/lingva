/// A variety-local expression whose lexical components and argument positions are authored separately.
public struct MultiwordExpression: Equatable, Identifiable, Sendable {
    public struct ArgumentBinding: Equatable, Sendable {
        public let argumentID: String
        public let positionID: String

        public init(positionID: String, argumentID: String) {
            self.argumentID = argumentID
            self.positionID = positionID
        }
    }

    public struct ArgumentPosition: Equatable, Identifiable, Sendable {
        public let id: String
        /// Optional local grammatical relation required of the selected clause argument.
        public let relationID: String?

        public init(id: String, relationID: String? = nil) {
            self.id = id
            self.relationID = relationID
        }
    }

    public struct Component: Equatable, Identifiable, Sendable {
        /// Entry selected by this component's word occurrence.
        public let entryID: String
        public let id: String

        public init(id: String, entryID: String) {
            self.entryID = entryID
            self.id = id
        }
    }

    public struct ComponentBinding: Equatable, Sendable {
        public let componentID: String
        public let wordID: String

        public init(componentID: String, wordID: String) {
            self.componentID = componentID
            self.wordID = wordID
        }
    }

    public struct ResolvedArgument: Equatable, Sendable {
        public let argument: ClauseReading.Argument
        public let position: ArgumentPosition

        public init(position: ArgumentPosition, argument: ClauseReading.Argument) {
            self.argument = argument
            self.position = position
        }
    }

    public struct ResolvedComponent: Equatable, Sendable {
        public let component: Component
        public let word: PreparedGrammaticalReading.Word

        public init(component: Component, word: PreparedGrammaticalReading.Word) {
            self.component = component
            self.word = word
        }
    }

    public struct ResolvedUse: Equatable, Sendable {
        public let arguments: [ResolvedArgument]
        public let clause: ClauseReading.Clause
        public let components: [ResolvedComponent]
        public let sense: Sense
        public let use: Use

        public init(
            use: Use, clause: ClauseReading.Clause, sense: Sense,
            components: [ResolvedComponent], arguments: [ResolvedArgument]
        ) {
            self.arguments = arguments
            self.clause = clause
            self.components = components
            self.sense = sense
            self.use = use
        }
    }

    public struct Sense: Equatable, Identifiable, Sendable {
        public let gloss: String
        public let id: String

        public init(id: String, gloss: String) {
            self.gloss = gloss
            self.id = id
        }
    }

    /// The caller's selection, scoped to a clause in the supplied interpretation.
    public struct Use: Equatable, Identifiable, Sendable {
        public let arguments: [ArgumentBinding]
        public let clauseID: String
        public let components: [ComponentBinding]
        public let expressionID: String
        public let id: String
        public let senseID: String

        public init(
            id: String, clauseID: String, expressionID: String, senseID: String,
            components: [ComponentBinding], arguments: [ArgumentBinding] = []
        ) {
            self.arguments = arguments
            self.clauseID = clauseID
            self.components = components
            self.expressionID = expressionID
            self.id = id
            self.senseID = senseID
        }
    }

    public let argumentPositions: [ArgumentPosition]
    public let components: [Component]
    public let id: String
    public let senses: [Sense]

    public init(id: String, senses: [Sense], components: [Component], argumentPositions: [ArgumentPosition] = []) {
        self.argumentPositions = argumentPositions
        self.components = components
        self.id = id
        self.senses = senses
    }
}
