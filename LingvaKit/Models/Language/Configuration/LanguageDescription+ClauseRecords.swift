struct DescriptionClausesRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case clausePatterns, constructions, expressions, phrasePatterns, relationIDs, roleIDs, usageRestrictionLinks, usageRestrictions
    }

    static let introducedFields: [(CodingKeys, Int)] = [
        (.clausePatterns, LanguageConfiguration.constructionPersistenceVersion),
        (.phrasePatterns, LanguageConfiguration.constructionPersistenceVersion),
        (.expressions, LanguageConfiguration.meaningPersistenceVersion),
        (.usageRestrictionLinks, LanguageConfiguration.usagePersistenceVersion),
        (.usageRestrictions, LanguageConfiguration.usagePersistenceVersion)
    ]
    static let nonnullOptionalFields: [CodingKeys] = [
        .clausePatterns, .expressions, .phrasePatterns, .usageRestrictionLinks, .usageRestrictions
    ]

    private let clausePatterns: [StrictConfigurationRecord<DescriptionClausePatternRecord>]?
    private let constructions: [StrictConfigurationRecord<DescriptionClauseConstructionRecord>]
    private let expressions: [StrictConfigurationRecord<DescriptionExpressionRecord>]?
    private let phrasePatterns: [StrictConfigurationRecord<DescriptionPhrasePatternRecord>]?
    private let relationIDs: Set<String>
    private let roleIDs: Set<String>
    private let usageRestrictionLinks: [StrictConfigurationRecord<DescriptionUsageRestrictionLinkRecord>]?
    private let usageRestrictions: [StrictConfigurationRecord<DescriptionUsageRestrictionRecord>]?

    init(_ structure: ClauseStructure) {
        clausePatterns = structure.clausePatterns.isEmpty ? nil : structure.clausePatterns.map { .init(.init($0)) }
        constructions = structure.constructions.map { .init(.init($0)) }
        expressions = structure.expressions.isEmpty ? nil : structure.expressions.map { .init(.init($0)) }
        phrasePatterns = structure.phrasePatterns.isEmpty ? nil : structure.phrasePatterns.map { .init(.init($0)) }
        relationIDs = structure.relationIDs
        roleIDs = structure.roleIDs
        usageRestrictionLinks = structure.usageRestrictionLinks.isEmpty ? nil : structure.usageRestrictionLinks.map { .init(.init($0)) }
        usageRestrictions = structure.usageRestrictions.isEmpty ? nil : structure.usageRestrictions.map { .init(.init($0)) }
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        clausePatterns = try fields.decodeIfPresent([StrictConfigurationRecord<DescriptionClausePatternRecord>].self, forKey: .clausePatterns)
        constructions = try fields.decode([StrictConfigurationRecord<DescriptionClauseConstructionRecord>].self, forKey: .constructions)
        expressions = try fields.decodeIfPresent([StrictConfigurationRecord<DescriptionExpressionRecord>].self, forKey: .expressions)
        phrasePatterns = try fields.decodeIfPresent([StrictConfigurationRecord<DescriptionPhrasePatternRecord>].self, forKey: .phrasePatterns)
        relationIDs = try fields.decodeUniqueSet(of: String.self, forKey: .relationIDs)
        roleIDs = try fields.decodeUniqueSet(of: String.self, forKey: .roleIDs)
        usageRestrictionLinks = try fields.decodeIfPresent(
            [StrictConfigurationRecord<DescriptionUsageRestrictionLinkRecord>].self, forKey: .usageRestrictionLinks
        )
        usageRestrictions = try fields.decodeIfPresent(
            [StrictConfigurationRecord<DescriptionUsageRestrictionRecord>].self, forKey: .usageRestrictions
        )
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encodeIfPresent(clausePatterns, forKey: .clausePatterns)
        try fields.encode(constructions, forKey: .constructions)
        try fields.encodeIfPresent(expressions, forKey: .expressions)
        try fields.encodeIfPresent(phrasePatterns, forKey: .phrasePatterns)
        try fields.encode(relationIDs.sorted(), forKey: .relationIDs)
        try fields.encode(roleIDs.sorted(), forKey: .roleIDs)
        try fields.encodeIfPresent(usageRestrictionLinks, forKey: .usageRestrictionLinks)
        try fields.encodeIfPresent(usageRestrictions, forKey: .usageRestrictions)
    }

    func makeClauses(words: WordStructure) throws -> ClauseStructure {
        try ClauseStructure(
            words: words, relationIDs: relationIDs, roleIDs: roleIDs,
            constructions: constructions.map { $0.value.makeConstruction() },
            phrasePatterns: phrasePatterns?.map { $0.value.makePattern() } ?? [],
            clausePatterns: clausePatterns?.map { $0.value.makePattern() } ?? [],
            expressions: expressions?.map { $0.value.makeExpression() } ?? [],
            usageRestrictions: usageRestrictions?.map { $0.value.makeRestriction(languageID: words.grammar.languageID) } ?? [],
            usageRestrictionLinks: usageRestrictionLinks?.map { $0.value.makeLink(languageID: words.grammar.languageID) } ?? []
        )
    }
}

struct DescriptionClauseReadingRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case clauses, constructionSelections, eventBindings, events, expressionUses, participants, phrases, readingID
        case scopeBindings, speechActs, usageSelections, wordOrder
    }

    static let introducedFields: [(CodingKeys, Int)] = [
        (.constructionSelections, LanguageConfiguration.constructionPersistenceVersion),
        (.eventBindings, LanguageConfiguration.meaningPersistenceVersion),
        (.expressionUses, LanguageConfiguration.meaningPersistenceVersion),
        (.scopeBindings, LanguageConfiguration.scopeAndActsPersistenceVersion),
        (.speechActs, LanguageConfiguration.scopeAndActsPersistenceVersion),
        (.usageSelections, LanguageConfiguration.usagePersistenceVersion)
    ]
    static let nonnullOptionalFields: [CodingKeys] = [
        .constructionSelections, .eventBindings, .expressionUses, .scopeBindings, .speechActs, .usageSelections
    ]

    let readingID: String

    private let clauses: [StrictConfigurationRecord<DescriptionClauseRecord>]
    private let constructionSelections: [StrictConfigurationRecord<DescriptionConstructionSelectionRecord>]?
    private let eventBindings: [StrictConfigurationRecord<DescriptionEventBindingRecord>]?
    private let events: [StrictConfigurationRecord<DescriptionClauseEventRecord>]
    private let expressionUses: [StrictConfigurationRecord<DescriptionExpressionUseRecord>]?
    private let participants: [StrictConfigurationRecord<DescriptionClauseParticipantRecord>]
    private let phrases: [StrictConfigurationRecord<DescriptionClausePhraseRecord>]
    private let scopeBindings: [StrictConfigurationRecord<DescriptionScopeBindingRecord>]?
    private let speechActs: [StrictConfigurationRecord<DescriptionSpeechActRecord>]?
    private let usageSelections: [StrictConfigurationRecord<DescriptionUsageSelectionRecord>]?
    private let wordOrder: [String]?

    init(_ reading: ClauseReading) {
        clauses = reading.clauses.map { .init(.init($0)) }
        constructionSelections = reading.constructionSelections.isEmpty ? nil : reading.constructionSelections.map { .init(.init($0)) }
        eventBindings = reading.eventBindings.isEmpty ? nil : reading.eventBindings.map { .init(.init($0)) }
        events = reading.events.map { .init(.init($0)) }
        expressionUses = reading.expressionUses.isEmpty ? nil : reading.expressionUses.map { .init(.init($0)) }
        participants = reading.participants.map { .init(.init($0)) }
        phrases = reading.phrases.map { .init(.init($0)) }
        readingID = reading.grammarReading.id
        scopeBindings = reading.scopeBindings.isEmpty ? nil : reading.scopeBindings.map { .init(.init($0)) }
        speechActs = reading.speechActs.isEmpty ? nil : reading.speechActs.map { .init(.init($0)) }
        usageSelections = reading.usageSelections.isEmpty ? nil : reading.usageSelections.map { .init(.init($0)) }
        wordOrder = reading.wordOrder
    }

    func makeClauseReading(reading: PreparedGrammaticalReading) -> ClauseReading {
        ClauseReading.withConstructionSelections(
            grammarReading: reading, clauses: clauses.map { $0.value.makeClause() },
            phrases: phrases.map { $0.value.makePhrase() }, events: events.map { $0.value.makeEvent() },
            participants: participants.map { $0.value.makeParticipant() }, wordOrder: wordOrder,
            constructionSelections: constructionSelections?.map { $0.value.makeSelection() } ?? []
        ).withMeaningSelections(
            expressionUses: expressionUses?.map { $0.value.makeUse() } ?? [],
            eventBindings: eventBindings?.map { $0.value.makeBinding() } ?? []
        ).withScopeAndActs(
            scopeBindings: scopeBindings?.map { $0.value.makeBinding() } ?? [],
            speechActs: speechActs?.map { $0.value.makeAssignment() } ?? []
        ).withUsageSelections(usageSelections?.map { $0.value.makeSelection() } ?? [])
    }
}

private struct DescriptionClauseAgreementRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case categories, controllers, defaultValues
    }

    let categories: Set<String>
    let controllers: [StrictConfigurationRecord<DescriptionClauseControllerRecord>]
    let defaultValues: [String: String]?

    init(_ agreement: ClauseStructure.Agreement) {
        categories = agreement.categories
        controllers = agreement.controllers.map { .init(.init($0)) }
        defaultValues = agreement.defaultValues
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        categories = try fields.decodeUniqueSet(of: String.self, forKey: .categories)
        controllers = try fields.decode([StrictConfigurationRecord<DescriptionClauseControllerRecord>].self, forKey: .controllers)
        do {
            defaultValues = try fields.decodeIfPresent([String: String].self, forKey: .defaultValues)
        } catch let error as DecodingError {
            throw error.preservingLiteralKey(at: fields.codingPath.count + 1)
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(categories.sorted(), forKey: .categories)
        try fields.encode(controllers, forKey: .controllers)
        try fields.encodeIfPresent(defaultValues, forKey: .defaultValues)
    }

    func makeAgreement() -> ClauseStructure.Agreement {
        .init(categories: categories, controllers: controllers.map { $0.value.makeController() }, defaultValues: defaultValues)
    }
}

private struct DescriptionClauseArgumentRealizationRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case kind, member
    }

    enum Kind: String, Codable {
        case overt, unexpressed, unknown
    }

    let realization: ClauseReading.Argument.Realization

    init(_ realization: ClauseReading.Argument.Realization) {
        self.realization = realization
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        switch kind {
        case .overt:
            let member = try fields.decode(StrictConfigurationRecord<DescriptionClauseMemberRecord>.self, forKey: .member)
            realization = .overt(member.value.makeMember())
        case .unexpressed, .unknown:
            if fields.contains(.member) {
                throw DecodingError.dataCorruptedError(forKey: .member, in: fields,
                                                       debugDescription: "only an overt argument can specify a member")
            }
            realization = kind == .unexpressed ? .unexpressed : .unknown
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch realization {
        case let .overt(member):
            try fields.encode(Kind.overt, forKey: .kind)
            try fields.encode(StrictConfigurationRecord(DescriptionClauseMemberRecord(member)), forKey: .member)
        case .unexpressed:
            try fields.encode(Kind.unexpressed, forKey: .kind)
        case .unknown:
            try fields.encode(Kind.unknown, forKey: .kind)
        }
    }
}

private struct DescriptionClauseArgumentRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case features, id, realization, relationID
    }

    let features: [String: StrictConfigurationRecord<DescriptionFeatureValueRecord>]
    let id: String
    let realization: StrictConfigurationRecord<DescriptionClauseArgumentRealizationRecord>
    let relationID: String

    init(_ argument: ClauseReading.Argument) {
        features = argument.features.mapValues { .init(.init($0)) }
        id = argument.id
        realization = .init(.init(argument.realization))
        relationID = argument.relationID
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        features = try fields.decodeClauseDictionary(of: StrictConfigurationRecord<DescriptionFeatureValueRecord>.self, forKey: .features)
        id = try fields.decode(String.self, forKey: .id)
        realization = try fields.decode(StrictConfigurationRecord<DescriptionClauseArgumentRealizationRecord>.self, forKey: .realization)
        relationID = try fields.decode(String.self, forKey: .relationID)
    }

    func makeArgument() -> ClauseReading.Argument {
        .init(id: id, relationID: relationID, realization: realization.value.realization,
              features: features.mapValues { $0.value.makeValue() })
    }
}

private struct DescriptionClauseConstructionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case agreement, id
    }

    let agreement: StrictConfigurationRecord<DescriptionClauseAgreementRecord>?
    let id: String

    init(_ construction: ClauseStructure.Construction) {
        agreement = construction.agreement.map { .init(.init($0)) }
        id = construction.id
    }

    func makeConstruction() -> ClauseStructure.Construction {
        .init(id: id, agreement: agreement?.value.makeAgreement())
    }
}

private struct DescriptionClauseControllerRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case relationID, when
    }

    let relationID: String
    let when: [String: String]

    init(_ controller: ClauseStructure.Controller) {
        relationID = controller.relationID
        when = controller.when
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        relationID = try fields.decode(String.self, forKey: .relationID)
        when = try fields.decodeClauseDictionary(of: String.self, forKey: .when)
    }

    func makeController() -> ClauseStructure.Controller {
        .init(relationID: relationID, when: when)
    }
}

private struct DescriptionClauseEventRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case clauseID, id, roles
    }

    let clauseID: String
    let id: String
    let roles: [StrictConfigurationRecord<DescriptionClauseRoleRecord>]

    init(_ event: ClauseReading.Event) {
        clauseID = event.clauseID
        id = event.id
        roles = event.roles.map { .init(.init($0)) }
    }

    func makeEvent() -> ClauseReading.Event {
        .init(id: id, clauseID: clauseID, roles: roles.map { $0.value.makeRole() })
    }
}

private struct DescriptionClauseMemberRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, kind
    }

    enum Kind: String, Codable {
        case phrase, word
    }

    let id: String
    let kind: Kind

    init(_ member: ClauseReading.Member) {
        switch member {
        case let .phrase(id):
            self.id = id
            kind = .phrase
        case let .word(id):
            self.id = id
            kind = .word
        }
    }

    func makeMember() -> ClauseReading.Member {
        switch kind {
        case .phrase: .phrase(id)
        case .word: .word(id)
        }
    }
}

private struct DescriptionClauseParticipantRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, label
    }

    let id: String
    let label: String?

    init(_ participant: ClauseReading.Participant) {
        id = participant.id
        label = participant.label
    }

    func makeParticipant() -> ClauseReading.Participant {
        .init(id: id, label: label)
    }
}

private struct DescriptionClausePhraseRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case headWordID, id, members
    }

    let headWordID: String?
    let id: String
    let members: [StrictConfigurationRecord<DescriptionClauseMemberRecord>]

    init(_ phrase: ClauseReading.Phrase) {
        headWordID = phrase.headWordID
        id = phrase.id
        members = phrase.members.map { .init(.init($0)) }
    }

    func makePhrase() -> ClauseReading.Phrase {
        .init(id: id, members: members.map { $0.value.makeMember() }, headWordID: headWordID)
    }
}

private struct DescriptionClauseRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case arguments, argumentsComplete, constructionID, id, phraseID, predicateWordID
    }

    let arguments: [StrictConfigurationRecord<DescriptionClauseArgumentRecord>]
    let argumentsComplete: Bool
    let constructionID: String?
    let id: String
    let phraseID: String?
    let predicateWordID: String

    init(_ clause: ClauseReading.Clause) {
        arguments = clause.arguments.map { .init(.init($0)) }
        argumentsComplete = clause.argumentsComplete
        constructionID = clause.constructionID
        id = clause.id
        phraseID = clause.phraseID
        predicateWordID = clause.predicateWordID
    }

    func makeClause() -> ClauseReading.Clause {
        .init(id: id, predicateWordID: predicateWordID, phraseID: phraseID, constructionID: constructionID,
              arguments: arguments.map { $0.value.makeArgument() }, argumentsComplete: argumentsComplete)
    }
}

private struct DescriptionClauseRoleRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case argumentID, participantID, roleID
    }

    let argumentID: String?
    let participantID: String
    let roleID: String

    init(_ role: ClauseReading.Role) {
        argumentID = role.argumentID
        participantID = role.participantID
        roleID = role.roleID
    }

    func makeRole() -> ClauseReading.Role {
        .init(roleID: roleID, participantID: participantID, argumentID: argumentID)
    }
}

private extension KeyedDecodingContainer {
    func decodeClauseDictionary<Value: Decodable>(of _: Value.Type, forKey key: Key) throws -> [String: Value] {
        do {
            return try decode([String: Value].self, forKey: key)
        } catch let error as DecodingError {
            throw error.preservingLiteralKey(at: codingPath.count + 1)
        }
    }
}
