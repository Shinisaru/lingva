struct DescriptionWordsRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case derivations, entries, exceptions, featureRules, grammar, patterns, realizationExceptions, realizationRules
    }

    private let derivations: [StrictConfigurationRecord<DescriptionDerivationRecord>]?
    private let entries: [StrictConfigurationRecord<DescriptionWordEntryRecord>]
    private let exceptions: [StrictConfigurationRecord<DescriptionWordExceptionRecord>]
    private let featureRules: [StrictConfigurationRecord<DescriptionFeatureRuleRecord>]?
    private let grammar: StrictConfigurationRecord<DescriptionGrammarRecord>
    private let patterns: [StrictConfigurationRecord<DescriptionWordPatternRecord>]
    private let realizationExceptions: [StrictConfigurationRecord<DescriptionRealizationExceptionRecord>]?
    private let realizationRules: [StrictConfigurationRecord<DescriptionRealizationRuleRecord>]?

    init(_ words: WordStructure) {
        self.derivations = words.derivations.isEmpty ? nil : words.derivations.map {
            StrictConfigurationRecord(DescriptionDerivationRecord($0))
        }
        self.entries = words.entries.map { StrictConfigurationRecord(DescriptionWordEntryRecord($0)) }
        self.exceptions = words.exceptions.map { StrictConfigurationRecord(DescriptionWordExceptionRecord($0)) }
        self.featureRules = words.featureRules.isEmpty ? nil : words.featureRules.values.sorted { $0.id < $1.id }.map {
            StrictConfigurationRecord(DescriptionFeatureRuleRecord($0))
        }
        self.grammar = StrictConfigurationRecord(DescriptionGrammarRecord(words.grammar))
        self.patterns = words.patterns.map { StrictConfigurationRecord(DescriptionWordPatternRecord($0)) }
        self.realizationExceptions = words.realizationExceptions.isEmpty ? nil : words.realizationExceptions.values.sorted { $0.id < $1.id }.map {
            StrictConfigurationRecord(DescriptionRealizationExceptionRecord($0))
        }
        self.realizationRules = words.realizationRules.isEmpty ? nil : words.realizationRules.values.sorted { $0.id < $1.id }.map {
            StrictConfigurationRecord(DescriptionRealizationRuleRecord($0))
        }
    }
}

extension DescriptionWordsRecord {
    static var introducedFields: [(CodingKeys, Int)] {
        [
            (.featureRules, LanguageConfiguration.grammarPersistenceVersion),
            (.derivations, LanguageConfiguration.morphologyPersistenceVersion),
            (.realizationExceptions, LanguageConfiguration.morphologyPersistenceVersion),
            (.realizationRules, LanguageConfiguration.morphologyPersistenceVersion)
        ]
    }

    static var nonnullOptionalFields: [CodingKeys] { [.featureRules, .derivations, .realizationExceptions, .realizationRules] }

    func makeWords(languageID: String) throws -> WordStructure {
        let grammar: Grammar
        do {
            grammar = try self.grammar.value.makeGrammar(languageID: languageID)
        } catch let error as Grammar.ValidationError {
            throw Grammar.ValidationError(path: ["grammar"] + error.path, reason: error.reason)
        }
        let patterns = try self.patterns.enumerated().map { index, record in
            try record.value.makePattern(path: ["patterns", String(index)])
        }
        let rules = try (featureRules ?? []).enumerated().map { index, rule in
            try rule.value.makeRule(categories: grammar.categories, at: ["featureRules", String(index)])
        }
        let entries = entries.map { $0.value.makeEntry() }
        let entryIDs = Set(entries.map(\.id))
        let realizationRules = try (realizationRules ?? []).enumerated().map { index, rule in
            try rule.value.makeRule(entryIDs: entryIDs, at: ["realizationRules", String(index)])
        }
        let words = try WordStructure.withRealizationExceptions(
            grammar: grammar, entries: entries, patterns: patterns, exceptions: exceptions.map { $0.value.makeException() },
            featureRules: rules, realizationRules: realizationRules,
            realizationExceptions: (realizationExceptions ?? []).map { $0.value.makeException() }
        )
        guard let derivations else { return words }
        return try words.replacingDerivations(derivations.map { $0.value.makeDerivation() })
    }

    func realizationRuleIndex(for id: String) -> Int? {
        realizationRules?.firstIndex { $0.value.id == id }
    }
}

struct DescriptionReadingRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, morphemes, phrase, wholeForms, words
    }

    private let id: String
    private let morphemes: [StrictConfigurationRecord<DescriptionMorphemeOccurrenceRecord>]
    private let phrase: PhonologicalPhrase
    private let wholeForms: [StrictConfigurationRecord<DescriptionWholeFormCoverageRecord>]?
    private let words: [StrictConfigurationRecord<DescriptionReadingWordRecord>]

    init(_ reading: PreparedGrammaticalReading, wholeForms: [WordStructure.WholeFormCoverage]?) {
        self.id = reading.id
        self.morphemes = reading.morphemes.map { StrictConfigurationRecord(DescriptionMorphemeOccurrenceRecord($0)) }
        self.phrase = reading.phrase
        self.wholeForms = wholeForms?.map { StrictConfigurationRecord(DescriptionWholeFormCoverageRecord($0)) }
        self.words = reading.words.map { StrictConfigurationRecord(DescriptionReadingWordRecord($0)) }
    }
}

extension DescriptionReadingRecord {
    static var introducedFields: [(CodingKeys, Int)] { [(.wholeForms, LanguageConfiguration.wholeFormCoverageVersion)] }

    static var nonnullOptionalFields: [CodingKeys] { [.wholeForms] }

    func makeReading(languageID: String) -> PreparedGrammaticalReading {
        PreparedGrammaticalReading(id: id, languageID: languageID, phrase: phrase, words: words.map { $0.value.makeWord() },
                                   morphemes: morphemes.map { $0.value.makeOccurrence() })
    }

    func makeWholeForms() -> [WordStructure.WholeFormCoverage] {
        (wholeForms ?? []).map { $0.value.makeCoverage() }
    }
}

struct DescriptionFeatureValueRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case kind, value
    }

    private enum Kind: String, Codable {
        case inapplicable, specified, unknown
    }

    private let value: PreparedGrammaticalReading.Feature.Value

    init(_ value: PreparedGrammaticalReading.Feature.Value) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        switch kind {
        case .specified:
            self.value = .specified(try fields.decode(String.self, forKey: .value))
        case .inapplicable, .unknown:
            if fields.contains(.value) {
                throw DecodingError.dataCorruptedError(forKey: .value, in: fields, debugDescription: "only a specified feature has a value")
            }
            self.value = kind == .inapplicable ? .inapplicable : .unknown
        }
    }
}

extension DescriptionFeatureValueRecord {
    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch value {
        case .inapplicable:
            try fields.encode(Kind.inapplicable, forKey: .kind)
        case let .specified(id):
            try fields.encode(Kind.specified, forKey: .kind)
            try fields.encode(id, forKey: .value)
        case .unknown:
            try fields.encode(Kind.unknown, forKey: .kind)
        }
    }

    func makeValue() -> PreparedGrammaticalReading.Feature.Value {
        value
    }
}

private struct DescriptionFeatureRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case realization, value
    }

    let realization: StrictConfigurationRecord<DescriptionRealizationRecord>
    let value: StrictConfigurationRecord<DescriptionFeatureValueRecord>

    init(_ feature: PreparedGrammaticalReading.Feature) {
        self.realization = StrictConfigurationRecord(DescriptionRealizationRecord(feature.realization))
        self.value = StrictConfigurationRecord(DescriptionFeatureValueRecord(feature.value))
    }

    func makeFeature() -> PreparedGrammaticalReading.Feature {
        .init(value: value.value.makeValue(), realization: realization.value.makeRealization())
    }
}

private struct DescriptionFormMorphemeRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, morphemeID
    }

    let id: String
    let morphemeID: String

    init(_ morpheme: WordForm.Morpheme) {
        self.id = morpheme.id
        self.morphemeID = morpheme.morphemeID
    }

    func makeMorpheme() -> WordForm.Morpheme {
        .init(id: id, morphemeID: morphemeID)
    }
}

private struct DescriptionGrammarRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case catalogUsage, categories, morphemes
    }

    let catalogUsage: StrictConfigurationRecord<DescriptionCatalogUsageRecord>?
    let categories: DescriptionLiteralMap<[String]>
    let morphemes: [StrictConfigurationRecord<DescriptionReusableMorphemeRecord>]

    init(_ grammar: Grammar) {
        self.catalogUsage = grammar.catalogUsage.map { StrictConfigurationRecord(DescriptionCatalogUsageRecord($0)) }
        self.categories = DescriptionLiteralMap(grammar.categories.mapValues { $0.sorted() })
        self.morphemes = grammar.morphemes.values.sorted { $0.id < $1.id }.map {
            StrictConfigurationRecord(DescriptionReusableMorphemeRecord($0))
        }
    }
}

extension DescriptionGrammarRecord {
    static var introducedFields: [(CodingKeys, Int)] { [(.catalogUsage, LanguageConfiguration.grammarPersistenceVersion)] }

    static var nonnullOptionalFields: [CodingKeys] { [.catalogUsage] }

    func makeGrammar(languageID: String) throws -> Grammar {
        let categories = try categories.value.sorted { $0.key < $1.key }.reduce(into: [String: Set<String>]()) { result, category in
            result[category.key] = try descriptionUniqueIDs(category.value, path: ["categories", category.key])
        }
        let morphemes = morphemes.map { $0.value.makeMorpheme() }
        if let catalogUsage {
            return try catalogUsage.value.makeGrammar(languageID: languageID, categories: categories, morphemes: morphemes)
        }
        return try Grammar(languageID: languageID, categories: categories, morphemes: morphemes)
    }
}

private struct DescriptionLexicalReferenceRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case cellID, entryID, formID, senseID
    }

    let cellID: String?
    let entryID: String
    let formID: String?
    let senseID: String?

    init(_ reference: PreparedGrammaticalReading.Word.LexicalReference) {
        self.cellID = reference.cellID
        self.entryID = reference.entryID
        self.formID = reference.formID
        self.senseID = reference.senseID
    }

}

extension DescriptionLexicalReferenceRecord {
    static var introducedFields: [(CodingKeys, Int)] { [(.cellID, LanguageConfiguration.morphologyPersistenceVersion)] }

    static var nonnullOptionalFields: [CodingKeys] { [.cellID] }

    func makeReference() -> PreparedGrammaticalReading.Word.LexicalReference {
        if let cellID { return .selectingCell(entryID: entryID, cellID: cellID, formID: formID, senseID: senseID) }
        return .init(entryID: entryID, formID: formID, senseID: senseID)
    }
}

/// Dynamic keys identify authored categories, including IDs that look like array indices.
struct DescriptionLiteralMap<Value: Codable>: Codable {
    let value: [String: Value]

    init(_ value: [String: Value]) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        do {
            self.value = try decoder.singleValueContainer().decode([String: Value].self)
        } catch let error as DecodingError {
            throw error.preservingLiteralKey(at: decoder.codingPath.count)
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.singleValueContainer()
        try fields.encode(value)
    }
}

private struct DescriptionMorphemeOccurrenceRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case grammaticalWordID, id, morphemeID, prosodicHost, spans
    }

    let grammaticalWordID: String
    let id: String
    let morphemeID: String
    let prosodicHost: StrictConfigurationRecord<DescriptionWordAddressRecord>?
    let spans: [StrictConfigurationRecord<DescriptionSpanRecord>]

    init(_ occurrence: PreparedGrammaticalReading.MorphemeOccurrence) {
        self.grammaticalWordID = occurrence.grammaticalWordID
        self.id = occurrence.id
        self.morphemeID = occurrence.morphemeID
        self.prosodicHost = occurrence.prosodicHost.map { StrictConfigurationRecord(DescriptionWordAddressRecord($0)) }
        self.spans = occurrence.spans.map { StrictConfigurationRecord(DescriptionSpanRecord($0)) }
    }

    func makeOccurrence() -> PreparedGrammaticalReading.MorphemeOccurrence {
        .init(id: id, morphemeID: morphemeID, grammaticalWordID: grammaticalWordID,
              spans: spans.map { $0.value.makeSpan() }, prosodicHost: prosodicHost?.value.makeAddress())
    }
}

private struct DescriptionReadingWordRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case features, id, lexicalReference
    }

    let features: DescriptionLiteralMap<StrictConfigurationRecord<DescriptionFeatureRecord>>
    let id: String
    let lexicalReference: StrictConfigurationRecord<DescriptionLexicalReferenceRecord>?

    init(_ word: PreparedGrammaticalReading.Word) {
        self.features = DescriptionLiteralMap(word.features.mapValues { StrictConfigurationRecord(DescriptionFeatureRecord($0)) })
        self.id = word.id
        self.lexicalReference = word.lexicalReference.map { StrictConfigurationRecord(DescriptionLexicalReferenceRecord($0)) }
    }

    func makeWord() -> PreparedGrammaticalReading.Word {
        let features = features.value.mapValues { $0.value.makeFeature() }
        if let lexicalReference {
            return .withLexicalReference(id: id, reference: lexicalReference.value.makeReference(), features: features)
        }
        return .withFeatures(id: id, features: features)
    }
}

private struct DescriptionRealizationRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case kind, morphemeID
    }

    private enum Kind: String, Codable {
        case morpheme, unasserted, zero
    }

    private let realization: PreparedGrammaticalReading.Feature.Realization

    init(_ realization: PreparedGrammaticalReading.Feature.Realization) {
        self.realization = realization
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        switch kind {
        case .morpheme:
            self.realization = .morpheme(try fields.decode(String.self, forKey: .morphemeID))
        case .unasserted, .zero:
            if fields.contains(.morphemeID) {
                throw DecodingError.dataCorruptedError(forKey: .morphemeID, in: fields, debugDescription: "an overt realization is required")
            }
            self.realization = kind == .zero ? .zero : .unasserted
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch realization {
        case let .morpheme(id):
            try fields.encode(Kind.morpheme, forKey: .kind)
            try fields.encode(id, forKey: .morphemeID)
        case .unasserted:
            try fields.encode(Kind.unasserted, forKey: .kind)
        case .zero:
            try fields.encode(Kind.zero, forKey: .kind)
        }
    }

    func makeRealization() -> PreparedGrammaticalReading.Feature.Realization {
        realization
    }
}

private struct DescriptionReusableMorphemeRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, licensedBundles
    }

    let id: String
    let licensedBundles: [DescriptionLiteralMap<String>]

    init(_ morpheme: Grammar.Morpheme) {
        self.id = morpheme.id
        self.licensedBundles = morpheme.licensedBundles.map { DescriptionLiteralMap($0) }
    }

    func makeMorpheme() -> Grammar.Morpheme {
        .withLicensedBundles(id: id, licensedBundles: licensedBundles.map(\.value))
    }
}

private struct DescriptionSenseRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case gloss, id
    }

    let gloss: String
    let id: String

    init(_ sense: WordEntry.Sense) {
        self.gloss = sense.gloss
        self.id = sense.id
    }

    func makeSense() -> WordEntry.Sense {
        .init(id: id, gloss: gloss)
    }
}

private struct DescriptionSpanRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case segments, wordIndex
    }

    let segments: [Int]
    let wordIndex: Int

    init(_ span: PreparedGrammaticalReading.Span) {
        self.segments = [span.segments.lowerBound, span.segments.upperBound]
        self.wordIndex = span.wordIndex
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let segments = try fields.decode([Int].self, forKey: .segments)
        if segments.count != 2 || segments[0] > segments[1] {
            throw DecodingError.dataCorruptedError(forKey: .segments, in: fields,
                                                  debugDescription: "a span needs two offsets in nondecreasing order")
        }
        self.segments = segments
        self.wordIndex = try fields.decode(Int.self, forKey: .wordIndex)
    }

    func makeSpan() -> PreparedGrammaticalReading.Span {
        .init(wordIndex: wordIndex, segments: segments[0]..<segments[1])
    }
}

private struct DescriptionWholeFormCoverageRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case grammaticalWordID, spokenPositions
    }

    let grammaticalWordID: String
    let spokenPositions: [StrictConfigurationRecord<DescriptionWordAddressRecord>]

    init(_ coverage: WordStructure.WholeFormCoverage) {
        grammaticalWordID = coverage.grammaticalWordID
        spokenPositions = coverage.spokenPositions.map { StrictConfigurationRecord(DescriptionWordAddressRecord($0)) }
    }

    func makeCoverage() -> WordStructure.WholeFormCoverage {
        .init(grammaticalWordID: grammaticalWordID, spokenPositions: spokenPositions.map { $0.value.makeAddress() })
    }
}

private struct DescriptionWordAddressRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case readingID, wordIndex
    }

    let readingID: String
    let wordIndex: Int

    init(_ address: PreparedGrammaticalReading.WordAddress) {
        self.readingID = address.readingID
        self.wordIndex = address.wordIndex
    }

    func makeAddress() -> PreparedGrammaticalReading.WordAddress {
        .init(readingID: readingID, wordIndex: wordIndex)
    }
}

private struct DescriptionWordEntryRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case forms, id, paradigm, senses
    }

    let forms: [StrictConfigurationRecord<DescriptionWordFormRecord>]
    let id: String
    let paradigm: [StrictConfigurationRecord<DescriptionParadigmCellRecord>]?
    let senses: [StrictConfigurationRecord<DescriptionSenseRecord>]

    init(_ entry: WordEntry) {
        self.forms = entry.forms.map { StrictConfigurationRecord(DescriptionWordFormRecord($0)) }
        self.id = entry.id
        self.paradigm = entry.paradigm?.map { StrictConfigurationRecord(DescriptionParadigmCellRecord($0)) }
        self.senses = entry.senses.map { StrictConfigurationRecord(DescriptionSenseRecord($0)) }
    }
}

extension DescriptionWordEntryRecord {
    static var introducedFields: [(CodingKeys, Int)] { [(.paradigm, LanguageConfiguration.morphologyPersistenceVersion)] }

    static var nonnullOptionalFields: [CodingKeys] { [.paradigm] }

    func makeEntry() -> WordEntry {
        let senses = senses.map { $0.value.makeSense() }
        let forms = forms.map { $0.value.makeForm() }
        if let paradigm { return .withParadigm(id: id, senses: senses, forms: forms, cells: paradigm.map { $0.value.makeCell() }) }
        return .init(id: id, senses: senses, forms: forms)
    }
}

private struct DescriptionWordExceptionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case effect, entryID, formID, id, patternID
    }

    private enum Effect: String, Codable {
        case additional, replacement
    }

    let entryID: String
    let formID: String
    let id: String
    let patternID: String
    private let effect: Effect

    init(_ exception: WordStructure.Exception) {
        switch exception.effect {
        case .additional: self.effect = .additional
        case .replacement: self.effect = .replacement
        }
        self.entryID = exception.entryID
        self.formID = exception.formID
        self.id = exception.id
        self.patternID = exception.patternID
    }

    func makeException() -> WordStructure.Exception {
        .init(id: id, entryID: entryID, formID: formID, patternID: patternID,
              effect: effect == .additional ? .additional : .replacement)
    }
}

private struct DescriptionWordFormRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case features, id, morphemes, order, phonologicalFormIDs
    }

    let features: DescriptionLiteralMap<StrictConfigurationRecord<DescriptionFeatureRecord>>
    let id: String
    let morphemes: [StrictConfigurationRecord<DescriptionFormMorphemeRecord>]?
    let order: [String]?
    let phonologicalFormIDs: [String]?

    init(_ form: WordForm) {
        self.features = DescriptionLiteralMap(form.features.mapValues { StrictConfigurationRecord(DescriptionFeatureRecord($0)) })
        self.id = form.id
        self.morphemes = form.morphemes?.map { StrictConfigurationRecord(DescriptionFormMorphemeRecord($0)) }
        self.order = form.order
        self.phonologicalFormIDs = form.phonologicalFormIDs
    }

    func makeForm() -> WordForm {
        .init(id: id, features: features.value.mapValues { $0.value.makeFeature() },
              morphemes: morphemes?.map { $0.value.makeMorpheme() }, order: order, phonologicalFormIDs: phonologicalFormIDs)
    }
}

private struct DescriptionWordOrderRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case first, kind, second
    }

    private enum Kind: String, Codable {
        case before, eitherOrder
    }

    let first: String
    let second: String
    private let kind: Kind

    init(_ order: WordStructure.Pattern.Order) {
        switch order {
        case let .before(first, second):
            self.first = first
            self.second = second
            self.kind = .before
        case let .eitherOrder(first, second):
            self.first = first
            self.second = second
            self.kind = .eitherOrder
        }
    }

    func makeOrder() -> WordStructure.Pattern.Order {
        switch kind {
        case .before: .before(first, second)
        case .eitherOrder: .eitherOrder(first, second)
        }
    }
}

private struct DescriptionWordPatternRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case entryIDs, id, order, when
    }

    let entryIDs: [String]?
    let id: String
    let order: StrictConfigurationRecord<DescriptionWordOrderRecord>
    let when: DescriptionLiteralMap<String>

    init(_ pattern: WordStructure.Pattern) {
        self.entryIDs = pattern.entryIDs?.sorted()
        self.id = pattern.id
        self.order = StrictConfigurationRecord(DescriptionWordOrderRecord(pattern.order))
        self.when = DescriptionLiteralMap(pattern.when)
    }

    func makePattern(path: [String]) throws -> WordStructure.Pattern {
        let entryIDs = try entryIDs.map { try descriptionUniqueIDs($0, path: path + ["entryIDs"]) }
        return .init(id: id, order: order.value.makeOrder(), entryIDs: entryIDs, when: when.value)
    }
}

private func descriptionUniqueIDs(_ ids: [String], path: [String]) throws -> Set<String> {
    try ids.enumerated().reduce(into: Set<String>()) { seen, row in
        if !seen.insert(row.element).inserted {
            throw Grammar.ValidationError(path: path + [String(row.offset)], reason: "duplicate ID `\(row.element)`")
        }
    }
}
