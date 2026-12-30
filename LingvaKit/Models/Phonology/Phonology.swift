/// The inventory and allophonic rules of one language variety.
public struct Phonology: Codable, Equatable {
    public enum Diagnostic: Equatable {
        case conflictingOutputs(target: Phoneme.ID, first: RuleDeclaration, second: RuleDeclaration)
        case emptyTargetClass(id: PhonemeClass.ID)
        case unlicensedTarget(target: Phoneme.ID)
        case unreachableElsewhere(target: Phoneme.ID)
        case unreachableFeatureChange(target: Phoneme.ID, rule: AllophonicRule.FeatureChange, reason: String)
        case unreachableRule(target: Phoneme.ID, rule: AllophonicRule, reason: String)
        case unreachableSequenceSlot(ruleID: SequenceRule.ID, index: Int)
        case unreachableVariation(target: Phoneme.ID, rule: AllophonicVariation, reason: String)
    }

    private enum CodingKeys: String, CodingKey {
        case alternatingSecondaryStress, classRules, elsewherePhones, forbiddenJunctures, grammaticalRules, moraicAnalysis, nonlocalRules
        case phonemeClasses, phonemeRules, phonemes, phrasePhonology
        case primaryStressRule, processStages, sequenceRules, surfaceProfiles, syllabificationPreference, syllablePatterns, toneIDs
        case variationRules, weightCriterion
    }

    private enum LegacyKeys: String, CodingKey {
        case allophonicRules, phonemes
    }

    /// Effective rules after expanding class targets against this inventory.
    public let allophonicRules: [Phoneme.ID: AllophonicRuleSet]
    /// Assigns secondary stress to every other syllable before the selected primary.
    public let alternatingSecondaryStress: Bool
    public let classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>]
    public let elsewherePhones: [Phoneme.ID: Phone]
    public let forbiddenJunctures: [ForbiddenJuncture]
    public let grammaticalRules: [GrammaticalPhoneRule]
    public let moraicAnalysis: MoraicAnalysis?
    public let nonlocalRules: [NonlocalPhonotacticRule]
    public let phonemeClasses: [PhonemeClass.ID: PhonemeClass]
    public let phonemeRules: [Phoneme.ID: Set<AllophonicRule>]
    public let phonemes: [Phoneme.ID: Phoneme]
    public let phrasePhonology: PhrasePhonology?
    public let primaryStressRule: PrimaryStressRule?
    public let processStages: [ProcessStage]
    public let sequenceRules: [SequenceRule]
    public let surfaceProfiles: [Phoneme.ID: SurfaceProfile]
    public let syllabificationPreference: SyllabificationPreference
    /// Each declared constituent must match one complete alternative in its set.
    public let syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>]
    public let toneIDs: Set<String>
    public let variationRules: [Phoneme.ID: Set<AllophonicVariation>]
    public let weightCriterion: SyllableWeightCriterion?
    let requiresCompleteWord: Bool

    public init(allophonicRules: [Phoneme.ID: AllophonicRuleSet], phonemes: [Phoneme.ID: Phoneme]) throws {
        try self.init(allophonicRules: allophonicRules, phonemeClasses: [:], phonemes: phonemes)
    }

    public init(
        allophonicRules: [Phoneme.ID: AllophonicRuleSet],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass], phonemes: [Phoneme.ID: Phoneme]
    ) throws {
        try self.init(
            elsewherePhones: allophonicRules.compactMapValues(\.elsewhere), phonemeClasses: phonemeClasses,
            phonemeRules: allophonicRules.mapValues(\.rules).filter { !$0.value.isEmpty }, phonemes: phonemes,
            variationRules: allophonicRules.mapValues(\.variations).filter { !$0.value.isEmpty }
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme]
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses,
            phonemeRules: phonemeRules, phonemes: phonemes, toneIDs: []
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], toneIDs: Set<String>
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses,
            phonemeRules: phonemeRules, phonemes: phonemes, syllablePatterns: [:], toneIDs: toneIDs
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>],
        toneIDs: Set<String> = []
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses,
            phonemeRules: phonemeRules, phonemes: phonemes, syllablePatterns: syllablePatterns, toneIDs: toneIDs,
            moraicAnalysis: nil, primaryStressRule: nil, weightCriterion: nil
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [:],
        toneIDs: Set<String> = [], moraicAnalysis: MoraicAnalysis? = nil, primaryStressRule: PrimaryStressRule? = nil,
        weightCriterion: SyllableWeightCriterion? = nil
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses,
            phonemeRules: phonemeRules, phonemes: phonemes, syllablePatterns: syllablePatterns,
            toneIDs: toneIDs, moraicAnalysis: moraicAnalysis, primaryStressRule: primaryStressRule,
            weightCriterion: weightCriterion, syllabificationPreference: .unranked
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [:],
        toneIDs: Set<String> = [], moraicAnalysis: MoraicAnalysis? = nil, primaryStressRule: PrimaryStressRule? = nil,
        weightCriterion: SyllableWeightCriterion? = nil, syllabificationPreference: SyllabificationPreference
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses,
            phonemeRules: phonemeRules, phonemes: phonemes, syllablePatterns: syllablePatterns, toneIDs: toneIDs,
            moraicAnalysis: moraicAnalysis, primaryStressRule: primaryStressRule, weightCriterion: weightCriterion,
            syllabificationPreference: syllabificationPreference, surfaceProfiles: [:]
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [:],
        toneIDs: Set<String> = [], moraicAnalysis: MoraicAnalysis? = nil, primaryStressRule: PrimaryStressRule? = nil,
        weightCriterion: SyllableWeightCriterion? = nil, syllabificationPreference: SyllabificationPreference = .unranked,
        surfaceProfiles: [Phoneme.ID: SurfaceProfile]
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses,
            phonemeRules: phonemeRules, phonemes: phonemes, syllablePatterns: syllablePatterns, toneIDs: toneIDs,
            moraicAnalysis: moraicAnalysis, primaryStressRule: primaryStressRule, weightCriterion: weightCriterion,
            syllabificationPreference: syllabificationPreference, surfaceProfiles: surfaceProfiles, processStages: []
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [:],
        toneIDs: Set<String> = [], moraicAnalysis: MoraicAnalysis? = nil, primaryStressRule: PrimaryStressRule? = nil,
        weightCriterion: SyllableWeightCriterion? = nil, syllabificationPreference: SyllabificationPreference = .unranked,
        surfaceProfiles: [Phoneme.ID: SurfaceProfile], processStages: [ProcessStage]
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses,
            phonemeRules: phonemeRules, phonemes: phonemes, syllablePatterns: syllablePatterns, toneIDs: toneIDs,
            moraicAnalysis: moraicAnalysis, primaryStressRule: primaryStressRule, weightCriterion: weightCriterion,
            syllabificationPreference: syllabificationPreference, surfaceProfiles: surfaceProfiles, processStages: processStages,
            sequenceRules: []
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [:],
        toneIDs: Set<String> = [], moraicAnalysis: MoraicAnalysis? = nil, primaryStressRule: PrimaryStressRule? = nil,
        weightCriterion: SyllableWeightCriterion? = nil, syllabificationPreference: SyllabificationPreference = .unranked,
        surfaceProfiles: [Phoneme.ID: SurfaceProfile] = [:], processStages: [ProcessStage] = [], sequenceRules: [SequenceRule]
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses, phonemeRules: phonemeRules,
            phonemes: phonemes, syllablePatterns: syllablePatterns, toneIDs: toneIDs, moraicAnalysis: moraicAnalysis,
            primaryStressRule: primaryStressRule, weightCriterion: weightCriterion, syllabificationPreference: syllabificationPreference,
            surfaceProfiles: surfaceProfiles, processStages: processStages, sequenceRules: sequenceRules, variationRules: [:]
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [:],
        toneIDs: Set<String> = [], moraicAnalysis: MoraicAnalysis? = nil, primaryStressRule: PrimaryStressRule? = nil,
        weightCriterion: SyllableWeightCriterion? = nil, syllabificationPreference: SyllabificationPreference = .unranked,
        surfaceProfiles: [Phoneme.ID: SurfaceProfile] = [:], processStages: [ProcessStage] = [], sequenceRules: [SequenceRule] = [],
        variationRules: [Phoneme.ID: Set<AllophonicVariation>]
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses, phonemeRules: phonemeRules,
            phonemes: phonemes, syllablePatterns: syllablePatterns, toneIDs: toneIDs, moraicAnalysis: moraicAnalysis,
            primaryStressRule: primaryStressRule, weightCriterion: weightCriterion, syllabificationPreference: syllabificationPreference,
            surfaceProfiles: surfaceProfiles, processStages: processStages, sequenceRules: sequenceRules, variationRules: variationRules,
            phrasePhonology: nil
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [:],
        toneIDs: Set<String> = [], moraicAnalysis: MoraicAnalysis? = nil, primaryStressRule: PrimaryStressRule? = nil,
        weightCriterion: SyllableWeightCriterion? = nil, syllabificationPreference: SyllabificationPreference = .unranked,
        surfaceProfiles: [Phoneme.ID: SurfaceProfile] = [:], processStages: [ProcessStage] = [], sequenceRules: [SequenceRule] = [],
        variationRules: [Phoneme.ID: Set<AllophonicVariation>] = [:], phrasePhonology: PhrasePhonology?
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses, phonemeRules: phonemeRules,
            phonemes: phonemes, syllablePatterns: syllablePatterns, toneIDs: toneIDs, moraicAnalysis: moraicAnalysis,
            primaryStressRule: primaryStressRule, weightCriterion: weightCriterion, syllabificationPreference: syllabificationPreference,
            surfaceProfiles: surfaceProfiles, processStages: processStages, sequenceRules: sequenceRules, variationRules: variationRules,
            phrasePhonology: phrasePhonology, forbiddenJunctures: []
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [:],
        toneIDs: Set<String> = [], moraicAnalysis: MoraicAnalysis? = nil, primaryStressRule: PrimaryStressRule? = nil,
        weightCriterion: SyllableWeightCriterion? = nil, syllabificationPreference: SyllabificationPreference = .unranked,
        surfaceProfiles: [Phoneme.ID: SurfaceProfile] = [:], processStages: [ProcessStage] = [], sequenceRules: [SequenceRule] = [],
        variationRules: [Phoneme.ID: Set<AllophonicVariation>] = [:], phrasePhonology: PhrasePhonology? = nil,
        forbiddenJunctures: [ForbiddenJuncture]
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses, phonemeRules: phonemeRules,
            phonemes: phonemes, syllablePatterns: syllablePatterns, toneIDs: toneIDs, moraicAnalysis: moraicAnalysis,
            primaryStressRule: primaryStressRule, weightCriterion: weightCriterion, syllabificationPreference: syllabificationPreference,
            surfaceProfiles: surfaceProfiles, processStages: processStages, sequenceRules: sequenceRules, variationRules: variationRules,
            phrasePhonology: phrasePhonology, forbiddenJunctures: forbiddenJunctures, grammaticalRules: []
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [:],
        toneIDs: Set<String> = [], moraicAnalysis: MoraicAnalysis? = nil, primaryStressRule: PrimaryStressRule? = nil,
        weightCriterion: SyllableWeightCriterion? = nil, syllabificationPreference: SyllabificationPreference = .unranked,
        surfaceProfiles: [Phoneme.ID: SurfaceProfile] = [:], processStages: [ProcessStage] = [], sequenceRules: [SequenceRule] = [],
        variationRules: [Phoneme.ID: Set<AllophonicVariation>] = [:], phrasePhonology: PhrasePhonology? = nil,
        forbiddenJunctures: [ForbiddenJuncture] = [], grammaticalRules: [GrammaticalPhoneRule] = [],
        alternatingSecondaryStress: Bool = false
    ) throws {
        try self.init(
            classRules: classRules, elsewherePhones: elsewherePhones, phonemeClasses: phonemeClasses, phonemeRules: phonemeRules,
            phonemes: phonemes, syllablePatterns: syllablePatterns, toneIDs: toneIDs, moraicAnalysis: moraicAnalysis,
            primaryStressRule: primaryStressRule, weightCriterion: weightCriterion, syllabificationPreference: syllabificationPreference,
            surfaceProfiles: surfaceProfiles, processStages: processStages, sequenceRules: sequenceRules, variationRules: variationRules,
            phrasePhonology: phrasePhonology, forbiddenJunctures: forbiddenJunctures, grammaticalRules: grammaticalRules,
            alternatingSecondaryStress: alternatingSecondaryStress, nonlocalRules: []
        )
    }

    public init(
        classRules: [PhonemeClass.ID: Set<ClassAllophonicRule>] = [:], elsewherePhones: [Phoneme.ID: Phone] = [:],
        phonemeClasses: [PhonemeClass.ID: PhonemeClass] = [:], phonemeRules: [Phoneme.ID: Set<AllophonicRule>] = [:],
        phonemes: [Phoneme.ID: Phoneme], syllablePatterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [:],
        toneIDs: Set<String> = [], moraicAnalysis: MoraicAnalysis? = nil, primaryStressRule: PrimaryStressRule? = nil,
        weightCriterion: SyllableWeightCriterion? = nil, syllabificationPreference: SyllabificationPreference = .unranked,
        surfaceProfiles: [Phoneme.ID: SurfaceProfile] = [:], processStages: [ProcessStage] = [], sequenceRules: [SequenceRule] = [],
        variationRules: [Phoneme.ID: Set<AllophonicVariation>] = [:], phrasePhonology: PhrasePhonology? = nil,
        forbiddenJunctures: [ForbiddenJuncture] = [], grammaticalRules: [GrammaticalPhoneRule] = [],
        alternatingSecondaryStress: Bool = false, nonlocalRules: [NonlocalPhonotacticRule]
    ) throws {
        if phonemes.isEmpty { throw LanguageConfigurationError.emptyPhonemeInventory }
        if let (key, phoneme) = phonemes.first(where: { $0.key != $0.value.id }) {
            throw LanguageConfigurationError.phonemeIDMismatch(key: key, id: phoneme.id)
        }
        if let (key, value) = phonemeClasses.first(where: { $0.key != $0.value.id }) {
            throw LanguageConfigurationError.phonemeClassIDMismatch(key: key, id: value.id)
        }

        if let issue = phrasePhonology?.invalidToneReference(in: toneIDs) {
            let path = [CodingKeys.phrasePhonology.rawValue] + issue.path.map { $0.intValue.map(String.init) ?? $0.stringValue }
            throw LanguageConfigurationError.invalidField(languageID: nil, path: path, reason: issue.reason)
        }

        var sequenceIDs: Set<SequenceRule.ID> = []
        try sequenceRules.enumerated().forEach { index, rule in
            let path = ["sequenceRules", String(index)]
            if !sequenceIDs.insert(rule.id).inserted {
                throw LanguageConfigurationError.invalidField(languageID: nil, path: path + ["id"], reason: "duplicate sequence rule with id `\(rule.id)`")
            }
            try rule.validateReferences(in: phonemes, classes: phonemeClasses, moraicAnalysis: moraicAnalysis, path: path)
        }
        try forbiddenJunctures.validateDeclarations(phonemes: phonemes, classes: phonemeClasses)
        try grammaticalRules.validateDeclarations(phonemes: phonemes, classes: phonemeClasses)
        try nonlocalRules.validateDeclarations(phonemes: phonemes, classes: phonemeClasses)
        try syllablePatterns.validateDeclarations(phonemes: phonemes, classes: phonemeClasses)
        try moraicAnalysis?.validate(in: phonemes)
        try primaryStressRule?.validate(inventory: phonemes, classes: phonemeClasses)
        if primaryStressRule?.weight != nil && weightCriterion != nil {
            throw LanguageConfigurationError.invalidField(
                languageID: nil, path: ["weightCriterion"], reason: "the primary stress rule already declares syllable weight"
            )
        }
        if alternatingSecondaryStress && primaryStressRule == nil {
            throw LanguageConfigurationError.invalidField(
                languageID: nil, path: ["alternatingSecondaryStress"], reason: "alternating secondary stress requires a primary stress rule"
            )
        }
        switch primaryStressRule {
        case .initialIfHeavyOtherwiseSecond where weightCriterion == nil:
            throw LanguageConfigurationError.missingWeightCriterion
        default: break
        }

        func validate(_ conditions: Set<AllophonicRule.Condition>) throws {
            if let id = conditions.compactMap(\.referencedPhonemeID).first(where: { phonemes[$0] == nil }) {
                throw LanguageConfigurationError.unknownRulePhoneme(id: id)
            }
            if let id = conditions.compactMap(\.referencedClassID).first(where: { phonemeClasses[$0] == nil }) {
                throw LanguageConfigurationError.unknownPhonemeClass(id: id)
            }
        }

        try phonemeRules.forEach { id, rules in
            if phonemes[id] == nil { throw LanguageConfigurationError.unknownRulePhoneme(id: id) }
            if rules.isEmpty { throw LanguageConfigurationError.emptyAllophonicRuleSet }
            try rules.forEach { try validate($0.conditions) }
        }
        try variationRules.sorted { $0.key < $1.key }.forEach { id, rules in
            if phonemes[id] == nil { throw LanguageConfigurationError.unknownRulePhoneme(id: id) }
            if rules.isEmpty { throw LanguageConfigurationError.emptyAllophonicRuleSet }
            try rules.sorted { $0.precedesForEncoding($1) }.enumerated().forEach { ruleIndex, rule in
                try rule.conditions.sortedForEncoding.enumerated().forEach { conditionIndex, condition in
                    if let reason = condition.invalidReference(in: phonemes, classes: phonemeClasses) {
                        let path = ["variationRules", id, String(ruleIndex), "conditions", String(conditionIndex), "matches", "value"]
                        throw LanguageConfigurationError.invalidField(languageID: nil, path: path, reason: reason)
                    }
                }
            }
        }
        var expanded = phonemeRules
        try classRules.forEach { id, rules in
            guard let definition = phonemeClasses[id] else { throw LanguageConfigurationError.unknownPhonemeClass(id: id) }
            if rules.isEmpty { throw LanguageConfigurationError.emptyAllophonicRuleSet }
            let members = Set(phonemes.values.filter(definition.contains).map(\.id))
            try rules.forEach { rule in
                try validate(rule.conditions)
                let outputs: [Phoneme.ID: Phone]
                switch rule.output {
                case let .fixed(phone):
                    outputs = Dictionary(uniqueKeysWithValues: members.map { ($0, phone) })
                case let .byMember(table):
                    if let error = Self.outputTableError(table, members: members, classID: id) { throw error }
                    outputs = table
                }
                outputs.forEach { member, phone in
                    expanded[member, default: []].insert(AllophonicRule(conditions: rule.conditions, output: phone))
                }
            }
        }
        let phoneTargets = Set(expanded.keys).union(variationRules.keys)
        var stageIDs: Set<ProcessStage.ID> = []
        try processStages.enumerated().forEach { index, stage in
            if let reason = stage.register(in: &stageIDs) {
                throw LanguageConfigurationError.invalidField(languageID: nil, path: ["processStages", String(index), "id"], reason: reason)
            }
        }
        try surfaceProfiles.forEach { id, profile in
            func invalidTarget(_ reason: String) -> LanguageConfigurationError {
                .invalidField(languageID: nil, path: ["surfaceProfiles", id], reason: reason)
            }
            guard let target = phonemes[id] else { throw invalidTarget("unknown surface target `\(id)`") }
            if phoneTargets.contains(id) || elsewherePhones[id] != nil {
                throw invalidTarget("surface target `\(id)` also has phone-output rules or an elsewhere phone")
            }
            switch target.kind {
            case .vowel where profile.features.contains(.primaryPlaces):
                throw invalidTarget("only a consonant target can receive primary places")
            default: break
            }
            let rules = profile.rules.sorted { $0.precedesForEncoding($1) }
            try rules.enumerated().forEach { ruleIndex, rule in
                try rule.visitReferences { reference, path in
                    if let reason = reference.invalidReason(in: phonemes, classes: phonemeClasses, stageIDs: stageIDs) {
                        throw LanguageConfigurationError.invalidField(languageID: nil,
                                                                     path: ["surfaceProfiles", id, "rules", String(ruleIndex)] + path,
                                                                     reason: reason)
                    }
                }
            }
        }
        try elsewherePhones.keys.forEach { id in
            if phonemes[id] == nil { throw LanguageConfigurationError.unknownRulePhoneme(id: id) }
            if !phoneTargets.contains(id) { throw LanguageConfigurationError.elsewhereWithoutRules(id: id) }
        }
        allophonicRules = try phoneTargets.reduce(into: [:]) { result, id in
            result[id] = try AllophonicRuleSet(elsewhere: elsewherePhones[id], rules: expanded[id] ?? [], variations: variationRules[id] ?? [])
        }
        self.alternatingSecondaryStress = alternatingSecondaryStress
        self.classRules = classRules
        self.elsewherePhones = elsewherePhones
        self.forbiddenJunctures = forbiddenJunctures
        self.grammaticalRules = grammaticalRules
        self.moraicAnalysis = moraicAnalysis
        self.nonlocalRules = nonlocalRules
        self.phonemeClasses = phonemeClasses
        self.phonemeRules = phonemeRules
        self.phonemes = phonemes
        self.phrasePhonology = phrasePhonology
        self.primaryStressRule = primaryStressRule
        self.processStages = processStages
        self.requiresCompleteWord = !sequenceRules.isEmpty || !processStages.isEmpty || surfaceProfiles.values.contains { $0.rules.contains { $0.trigger != nil } }
        self.sequenceRules = sequenceRules
        self.surfaceProfiles = surfaceProfiles
        self.syllabificationPreference = syllabificationPreference
        self.syllablePatterns = syllablePatterns
        self.toneIDs = toneIDs
        self.variationRules = variationRules
        self.weightCriterion = weightCriterion
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, onConnectedSpeechFormReference: { _, _ in })
    }

    init(from decoder: Decoder, onConnectedSpeechFormReference: @escaping (PhonologicalForm.ID, [CodingKey]) -> Void) throws {
        let version = decoder.userInfo[.languageConfigurationVersion] as? Int
        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        if version.map({ $0 < 5 }) ?? legacy.contains(.allophonicRules) {
            let fields = try decoder.strictContainer(keyedBy: LegacyKeys.self)
            let inventory = try fields.decodePhonemeInventory(forKey: .phonemes)
            let groups = try fields.nestedContainer(keyedBy: FieldName.self, forKey: .allophonicRules)
            let rules = try groups.allKeys.reduce(into: [Phoneme.ID: AllophonicRuleSet]()) { result, key in
                if inventory[key.stringValue] == nil {
                    throw DecodingError.dataCorruptedError(
                        forKey: key, in: groups, debugDescription: "unknown target phoneme with id `\(key.stringValue)`"
                    )
                }
                result[key.stringValue] = try AllophonicRuleSet(from: groups.superDecoder(forKey: key), inventory: inventory)
            }
            try self.init(allophonicRules: rules, phonemes: inventory)
            return
        }

        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let barePhraseProfile: PhrasePhonology?
        let declaresConnectedSpeech: Bool
        if version == nil, fields.contains(.phrasePhonology), try !fields.decodeNil(forKey: .phrasePhonology) {
            let profileDecoder = try fields.superDecoder(forKey: .phrasePhonology)
            barePhraseProfile = try PhrasePhonology(from: profileDecoder, onConnectedSpeechFormReference: onConnectedSpeechFormReference)
            declaresConnectedSpeech = try PhrasePhonology.declaresConnectedSpeech(in: profileDecoder)
        } else {
            barePhraseProfile = nil
            declaresConnectedSpeech = false
        }
        // An empty rule array still declares the connected-speech schema on bare input.
        let usesNonlocalRules = version.map { $0 >= 22 }
            ?? (fields.contains(.nonlocalRules) || declaresConnectedSpeech)
        if !usesNonlocalRules && fields.contains(.nonlocalRules) {
            throw DecodingError.dataCorruptedError(
                forKey: .nonlocalRules, in: fields, debugDescription: "nonlocalRules requires configuration schema version 22 or later"
            )
        }
        let nonlocalRules = usesNonlocalRules ? try fields.decode([NonlocalPhonotacticRule].self, forKey: .nonlocalRules) : []
        let usesExpandedStress = version.map { $0 >= 18 }
            ?? (usesNonlocalRules || fields.contains(.alternatingSecondaryStress) || (barePhraseProfile?.minimumSchemaVersion ?? 0) >= 18)
        if !usesExpandedStress && fields.contains(.alternatingSecondaryStress) {
            throw DecodingError.dataCorruptedError(
                forKey: .alternatingSecondaryStress, in: fields, debugDescription: "alternatingSecondaryStress requires configuration schema version 18"
            )
        }
        let alternating = usesExpandedStress ? try fields.decode(Bool.self, forKey: .alternatingSecondaryStress) : false
        let usesGrammar = version.map { $0 >= 17 } ?? (usesExpandedStress || fields.contains(.grammaticalRules))
        if !usesGrammar && fields.contains(.grammaticalRules) {
            throw DecodingError.dataCorruptedError(
                forKey: .grammaticalRules, in: fields, debugDescription: "grammaticalRules requires configuration schema version 17 or later"
            )
        }
        let grammar = usesGrammar ? try fields.decode([GrammaticalPhoneRule].self, forKey: .grammaticalRules) : []
        let usesJunctures = version.map { $0 >= 16 } ?? (usesGrammar || fields.contains(.forbiddenJunctures))
        if !usesJunctures && fields.contains(.forbiddenJunctures) {
            throw DecodingError.dataCorruptedError(
                forKey: .forbiddenJunctures, in: fields, debugDescription: "forbiddenJunctures requires configuration schema version 16 or later"
            )
        }
        let junctures = usesJunctures ? try fields.decode([ForbiddenJuncture].self, forKey: .forbiddenJunctures) : []
        let usesPhrasePhonology = version.map { $0 >= 15 } ?? (usesJunctures || fields.contains(.phrasePhonology))
        if !usesPhrasePhonology && fields.contains(.phrasePhonology) {
            throw DecodingError.dataCorruptedError(
                forKey: .phrasePhonology, in: fields, debugDescription: "phrasePhonology requires configuration schema version 15"
            )
        }
        let phraseProfile: PhrasePhonology?
        if version == nil && fields.contains(.phrasePhonology) {
            phraseProfile = barePhraseProfile
        } else if usesPhrasePhonology, try !fields.decodeNil(forKey: .phrasePhonology) {
            phraseProfile = try PhrasePhonology(from: fields.superDecoder(forKey: .phrasePhonology),
                                               onConnectedSpeechFormReference: onConnectedSpeechFormReference)
        } else {
            phraseProfile = nil
        }
        let usesVariations = version.map { $0 >= 14 } ?? (usesPhrasePhonology || fields.contains(.variationRules))
        if !usesVariations && fields.contains(.variationRules) {
            throw DecodingError.dataCorruptedError(
                forKey: .variationRules, in: fields, debugDescription: "variationRules requires configuration schema version 14"
            )
        }
        let usesSequences = version.map { $0 >= 13 } ?? (usesVariations || fields.contains(.sequenceRules))
        if !usesSequences && fields.contains(.sequenceRules) {
            throw DecodingError.dataCorruptedError(
                forKey: .sequenceRules, in: fields, debugDescription: "sequenceRules requires configuration schema version 13"
            )
        }
        let sequences = usesSequences ? try fields.decode([SequenceRule].self, forKey: .sequenceRules) : []
        let usesStages = version.map { $0 >= 12 } ?? (usesSequences || fields.contains(.processStages))
        if !usesStages && fields.contains(.processStages) {
            throw DecodingError.dataCorruptedError(
                forKey: .processStages, in: fields, debugDescription: "processStages requires configuration schema version 12"
            )
        }
        var stageIDs: Set<ProcessStage.ID> = []
        let stages: [ProcessStage] = usesStages ? try fields.decodeElements(forKey: .processStages) { item in
            let stage = try ProcessStage(from: item)
            if let reason = stage.register(in: &stageIDs) {
                throw DecodingError.dataCorrupted(.init(codingPath: item.codingPath + [FieldName(stringValue: "id")], debugDescription: reason))
            }
            return stage
        } : []
        let usesSurfaceProfiles = version.map { $0 >= 11 } ?? (usesStages || fields.contains(.surfaceProfiles))
        if !usesSurfaceProfiles && fields.contains(.surfaceProfiles) {
            throw DecodingError.dataCorruptedError(
                forKey: .surfaceProfiles, in: fields, debugDescription: "surfaceProfiles requires configuration schema version 11 or later"
            )
        }
        let usesPreference = version.map { $0 >= 9 } ?? (usesSurfaceProfiles || fields.contains(.syllabificationPreference))
        if !usesPreference && fields.contains(.syllabificationPreference) {
            throw DecodingError.dataCorruptedError(
                forKey: .syllabificationPreference, in: fields, debugDescription: "syllabificationPreference requires configuration schema version 9"
            )
        }
        let preference = usesPreference ? try fields.decode(SyllabificationPreference.self, forKey: .syllabificationPreference) : .unranked
        let prosodyKeys: [CodingKeys] = [.moraicAnalysis, .primaryStressRule, .weightCriterion]
        let usesProsody = version.map { $0 >= 8 } ?? (usesPreference || prosodyKeys.contains(where: fields.contains))
        if !usesProsody, let key = prosodyKeys.first(where: fields.contains) {
            throw DecodingError.dataCorruptedError(forKey: key, in: fields, debugDescription: "\(key.stringValue) requires configuration schema version 8")
        }
        let usesPatterns = version.map { $0 >= 7 } ?? (usesProsody || fields.contains(.syllablePatterns))
        if !usesPatterns && fields.contains(.syllablePatterns) {
            throw DecodingError.dataCorruptedError(
                forKey: .syllablePatterns, in: fields, debugDescription: "syllablePatterns requires configuration schema version 7 or later"
            )
        }
        let usesTones = version.map { $0 >= 6 } ?? (usesPatterns || fields.contains(.toneIDs))
        if !usesTones && fields.contains(.toneIDs) {
            throw DecodingError.dataCorruptedError(
                forKey: .toneIDs, in: fields, debugDescription: "toneIDs requires configuration schema version 6 or later"
            )
        }
        let tones = usesTones ? try fields.decodeUniqueSet(of: String.self, forKey: .toneIDs) : []
        let inventory = try fields.decodePhonemeInventory(forKey: .phonemes)
        let moraicAnalysis: MoraicAnalysis?
        if usesProsody, try !fields.decodeNil(forKey: .moraicAnalysis) {
            moraicAnalysis = try MoraicAnalysis(from: fields.superDecoder(forKey: .moraicAnalysis), inventory: inventory)
        } else {
            moraicAnalysis = nil
        }
        let weightCriterion = usesProsody ? try fields.decode(SyllableWeightCriterion?.self, forKey: .weightCriterion) : nil
        let classes = try fields.decode([PhonemeClass.ID: PhonemeClass].self, forKey: .phonemeClasses)
        if let (key, value) = classes.first(where: { $0.key != $0.value.id }) {
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath + [CodingKeys.phonemeClasses, FieldName(stringValue: key), FieldName(stringValue: "id")],
                debugDescription: LanguageConfigurationError.phonemeClassIDMismatch(key: key, id: value.id).message
            ))
        }
        let primaryStressRule: PrimaryStressRule?
        if usesProsody, try !fields.decodeNil(forKey: .primaryStressRule) {
            primaryStressRule = try PrimaryStressRule(from: fields.superDecoder(forKey: .primaryStressRule), inventory: inventory, classes: classes)
        } else {
            primaryStressRule = nil
        }
        if version == nil && primaryStressRule?.requiresExpandedSchema == true && !usesExpandedStress {
            throw DecodingError.keyNotFound(CodingKeys.alternatingSecondaryStress, .init(
                codingPath: fields.codingPath, debugDescription: "expanded stress rules require alternatingSecondaryStress"
            ))
        }

        let patterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = usesPatterns
            ? try fields.decodeSyllablePatterns(forKey: .syllablePatterns, phonemes: inventory, classes: classes)
            : [:]
        let phonemeRules = try Self.decodeRuleGroups(AllophonicRule.self, key: .phonemeRules, fields: fields) { id, item in
            if inventory[id] == nil { throw LanguageConfigurationError.unknownRulePhoneme(id: id) }
            return try AllophonicRule(from: item, allowingAdditionalKeys: [], inventory: inventory, classes: classes)
        }
        let classRules = try Self.decodeRuleGroups(ClassAllophonicRule.self, key: .classRules, fields: fields) { id, item in
            guard let definition = classes[id] else { throw LanguageConfigurationError.unknownPhonemeClass(id: id) }
            let rule = try ClassAllophonicRule(from: item, inventory: inventory, classes: classes)
            switch rule.output {
            case .fixed: break
            case let .byMember(table):
                let members = Set(inventory.values.filter(definition.contains).map(\.id))
                if let error = Self.outputTableError(table, members: members, classID: id) {
                    throw DecodingError.dataCorrupted(.init(
                        codingPath: item.codingPath + [FieldName(stringValue: "output"), FieldName(stringValue: "byMember")],
                        debugDescription: error.message
                    ))
                }
            }
            return rule
        }
        let profiles: [Phoneme.ID: SurfaceProfile]
        if usesSurfaceProfiles {
            let authored = try fields.decode([Phoneme.ID: AuthoredSurfaceProfile].self, forKey: .surfaceProfiles)
            profiles = try authored.mapValues { try $0.validated(in: inventory, classes: classes, stageIDs: stageIDs) }
            if !usesStages && profiles.values.contains(where: { $0.rules.contains { $0.trigger != nil } }) {
                throw DecodingError.keyNotFound(CodingKeys.processStages, .init(codingPath: decoder.codingPath,
                                                                                debugDescription: "nonlocal rules require processStages"))
            }
        } else {
            profiles = [:]
        }
        if let issue = phraseProfile?.invalidToneReference(in: tones) {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath + [CodingKeys.phrasePhonology] + issue.path,
                                                    debugDescription: issue.reason))
        }
        let variations = usesVariations ? try fields.decodeVariations(forKey: .variationRules, inventory: inventory, classes: classes) : [:]
        let elsewhere = try fields.decode([Phoneme.ID: Phone].self, forKey: .elsewherePhones)
        do {
            try self.init(classRules: classRules, elsewherePhones: elsewhere, phonemeClasses: classes,
                          phonemeRules: phonemeRules, phonemes: inventory, syllablePatterns: patterns, toneIDs: tones,
                          moraicAnalysis: moraicAnalysis, primaryStressRule: primaryStressRule, weightCriterion: weightCriterion,
                          syllabificationPreference: preference, surfaceProfiles: profiles, processStages: stages, sequenceRules: sequences,
                          variationRules: variations, phrasePhonology: phraseProfile, forbiddenJunctures: junctures,
                          grammaticalRules: grammar, alternatingSecondaryStress: alternating, nonlocalRules: nonlocalRules)
        } catch let error as LanguageConfigurationError {
            let path: [CodingKey]
            switch error {
            case let .invalidField(_, relativePath, reason):
                let keys: [FieldName]
                switch relativePath.first {
                case CodingKeys.forbiddenJunctures.rawValue, CodingKeys.grammaticalRules.rawValue, CodingKeys.nonlocalRules.rawValue,
                     CodingKeys.primaryStressRule.rawValue, CodingKeys.sequenceRules.rawValue:
                    keys = FieldName.indexedPath(relativePath)
                default: keys = relativePath.map(FieldName.init(stringValue:))
                }
                throw DecodingError.dataCorrupted(.init(
                    codingPath: decoder.codingPath + keys, debugDescription: reason
                ))
            case .missingWeightCriterion: path = [CodingKeys.weightCriterion]
            case let .elsewhereWithoutRules(id), let .unknownRulePhoneme(id):
                path = [CodingKeys.elsewherePhones, FieldName(stringValue: id)]
            default: path = []
            }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath + path, debugDescription: error.message))
        }
    }
}

public extension Phonology {
    /// Compares the authored rules and the full description of each inventory member.
    static func == (lhs: Phonology, rhs: Phonology) -> Bool {
        lhs.phonemeRules == rhs.phonemeRules && lhs.classRules == rhs.classRules && lhs.elsewherePhones == rhs.elsewherePhones
            && lhs.alternatingSecondaryStress == rhs.alternatingSecondaryStress && lhs.grammaticalRules == rhs.grammaticalRules
            && lhs.forbiddenJunctures == rhs.forbiddenJunctures && lhs.phrasePhonology == rhs.phrasePhonology
            && lhs.nonlocalRules == rhs.nonlocalRules
            && lhs.weightCriterion == rhs.weightCriterion && lhs.primaryStressRule == rhs.primaryStressRule && lhs.moraicAnalysis == rhs.moraicAnalysis
            && lhs.syllablePatterns == rhs.syllablePatterns && lhs.toneIDs == rhs.toneIDs
            && lhs.processStages == rhs.processStages && lhs.sequenceRules == rhs.sequenceRules && lhs.surfaceProfiles == rhs.surfaceProfiles
            && lhs.syllabificationPreference == rhs.syllabificationPreference && lhs.variationRules == rhs.variationRules
            && lhs.phonemeClasses == rhs.phonemeClasses && lhs.phonemes.count == rhs.phonemes.count
            && lhs.phonemes.allSatisfy { id, phoneme in
                guard let other = rhs.phonemes[id] else { return false }
                return phoneme.hasSameDescription(as: other)
            }
    }

    /// Identifies unreachable declarations and conflicting outputs in contexts licensed by this variety.
    var authoringDiagnostics: [Diagnostic] {
        let emptyTargets = phonemeClasses.values.filter { definition in
            classRules[definition.id] != nil && !phonemes.values.contains(where: definition.contains)
        }.map(\.id).sorted().map(Diagnostic.emptyTargetClass)
        let targets = Set(allophonicRules.keys).union(surfaceProfiles.keys).sorted()
        if targets.isEmpty && sequenceRules.isEmpty { return emptyTargets }
        let needsWordGraph = !forbiddenJunctures.isEmpty || !hardWordRules.isEmpty
        let contexts = !targets.isEmpty && !needsWordGraph ? licensedSyllableContexts : nil
        let junctures = needsWordGraph ? LicensedJunctureContexts(self) : nil
        let sequenceDiagnostics = sequenceRules.flatMap { rule in
            let firstImpossible = junctures?.firstUnreachableSlot(in: rule)
            return rule.pattern.enumerated().compactMap { index, match -> Diagnostic? in
                if index == firstImpossible || !phonemes.values.contains(where: { match.matches($0, classes: phonemeClasses) }) {
                    return .unreachableSequenceSlot(ruleID: rule.id, index: index)
                }
                return nil
            }
        }
        return emptyTargets + targets.flatMap { target -> [Diagnostic] in
            let occurrences = phonemes[target].flatMap { junctures?.occurrences(of: $0) ?? contexts?.occurrences(of: $0) }
            let isUnlicensed = occurrences?.isEmpty == true
            func junctureReason(for conditions: Set<AllophonicRule.Condition>) -> String? {
                if needsWordGraph && !isUnlicensed && !hasMatchingContext(for: conditions, occurrences: occurrences) {
                    return "no licensed occurrence of the target satisfies all conditions"
                }
                return nil
            }
            var diagnostics: [Diagnostic] = []
            if let ruleSet = allophonicRules[target] {
                let rules = ruleSet.rules.sorted { $0.precedesForEncoding($1) }
                diagnostics = rules.compactMap { rule in
                    (unreachableReason(for: rule.conditions) ?? junctureReason(for: rule.conditions)).map { .unreachableRule(target: target, rule: rule, reason: $0) }
                }
                let variations = ruleSet.variations.sorted { $0.precedesForEncoding($1) }
                diagnostics += variations.compactMap { rule in
                    if let reason = unreachableReason(for: rule.conditions) {
                        return .unreachableVariation(target: target, rule: rule, reason: reason)
                    }
                    if !isUnlicensed && !hasMatchingContext(for: rule.conditions, occurrences: occurrences) {
                        return .unreachableVariation(target: target, rule: rule, reason: "no licensed occurrence of the target satisfies all conditions")
                    }
                    return nil
                }
                if !isUnlicensed {
                    if ruleSet.elsewhere != nil, coversEveryContext(rules.map(\.conditions) + variations.map(\.conditions), occurrences: occurrences) {
                        diagnostics.append(.unreachableElsewhere(target: target))
                    }
                    if let phoneme = phonemes[target], ruleSet.rules.count + variations.count > 1 {
                        diagnostics += conflictingOutputs(for: phoneme, occurrences: occurrences)
                    }
                }
            } else if let profile = surfaceProfiles[target] {
                diagnostics = profile.rules.sorted { $0.precedesForEncoding($1) }.compactMap { rule in
                    let stages = stagesRead(by: rule)
                    if let reason = unreachableReason(for: rule.conditions, trigger: rule.trigger, after: stages) {
                        return .unreachableFeatureChange(target: target, rule: rule, reason: reason)
                    }
                    if let junctures, !isUnlicensed, let member = phonemes[target],
                       !junctures.supports(rule, on: member, unresolved: { unresolvedPredicates(for: $0, on: $1, after: stages) }) {
                        return .unreachableFeatureChange(target: target, rule: rule, reason: "no licensed occurrence supplies the required context")
                    }
                    return nil
                }
            }
            if isUnlicensed {
                diagnostics.append(.unlicensedTarget(target: target))
            }
            return diagnostics
        } + sequenceDiagnostics
    }

    func encode(to encoder: Encoder) throws {
        try encode(to: encoder, version: encoder.userInfo[.languageConfigurationVersion] as? Int ?? minimumSchemaVersion)
    }

    /// Realizes a fragment with unknown word edges. A profile containing a search, stage or sequence rule requires
    /// the complete word, including when that word consists of just this syllable.
    func realize(_ syllable: Syllable) throws -> SyllableRealization {
        let segments = try resolveSegments(in: [syllable])
        if requiresCompleteWord { throw CompletePhonologicalWordRequiredError() }
        let contexts: [LicensedSyllableContexts.Margins]?
        if !forbiddenJunctures.isEmpty || !hardWordRules.isEmpty {
            try validateNonlocalWord([syllable])
            let margins = licensedMargins(for: syllable)
            if margins.isEmpty { throw Syllable.ValidationError.noLicensedWordPosition }
            contexts = margins
        } else if let patterns = licensedSyllableContexts {
            contexts = [.init(next: .init(domain: .samePhonologicalWord, phonemes: patterns.first, wordEdge: true),
                              previous: .init(domain: .samePhonologicalWord, phonemes: patterns.last, wordEdge: true))]
        } else {
            contexts = nil
        }
        let canEndWord = contexts?.contains { $0.next.wordEdge } ?? true
        let transform = canEndWord ? openRightPhoneTransform(isCoda: !syllable.coda.isEmpty) : nil
        return try realize(syllable, startingAt: 0, in: segments, wordEdgesKnown: false,
                           contexts: contexts, atWordEnd: transform)
    }

    /// Realizes a complete, nonempty word in surface syllable order, including any sequence changes.
    func realize(phonologicalWord syllables: PhonologicalWord) throws -> [SyllableRealization] {
        if phrasePhonology?.hasRegressivePhoneRules == true {
            let word = try alignedRealization(phonologicalWord: syllables, includingProsody: false)
            return openRightPhones(word.trace.syllables, completions: word.finalCompletions)
        }
        return try wordLocalPhones(phonologicalWord: syllables)
    }

    /// Validates inventory references throughout the word before testing its declared patterns.
    func validate(phonologicalWord syllables: PhonologicalWord) throws {
        if syllables.isEmpty { throw EmptyPhonologicalWordError() }
        try syllables.enumerated().forEach { index, syllable in
            if let error = syllable.firstUnknownPhoneme(in: self, syllableIndex: index) { throw error }
        }
        try syllables.enumerated().forEach { index, syllable in
            if let error = syllable.firstPatternViolation(in: self, syllableIndex: index) { throw error }
        }
        if let error = firstJunctureViolation(in: syllables, edgesKnown: true) { throw error }
        try validateNonlocalWord(syllables)
    }
}

extension Phonology {
    func encode(to encoder: Encoder, version: Int) throws {
        if version < 5 {
            var fields = encoder.container(keyedBy: LegacyKeys.self)
            try fields.encode(allophonicRules, forKey: .allophonicRules)
            try fields.encode(phonemes, forKey: .phonemes)
        } else {
            var fields = encoder.container(keyedBy: CodingKeys.self)
            try fields.encode(classRules.mapValues { $0.sorted { $0.precedesForEncoding($1) } }, forKey: .classRules)
            try fields.encode(elsewherePhones, forKey: .elsewherePhones)
            try fields.encode(phonemeClasses, forKey: .phonemeClasses)
            try fields.encode(phonemeRules.mapValues { $0.sorted { $0.precedesForEncoding($1) } }, forKey: .phonemeRules)
            try fields.encode(phonemes, forKey: .phonemes)
            if version >= 22 { try fields.encode(nonlocalRules, forKey: .nonlocalRules) }
            if version >= 18 { try fields.encode(alternatingSecondaryStress, forKey: .alternatingSecondaryStress) }
            if version >= 17 { try fields.encode(grammaticalRules, forKey: .grammaticalRules) }
            if version >= 16 { try fields.encode(forbiddenJunctures, forKey: .forbiddenJunctures) }
            if version >= 15 { try fields.encode(phrasePhonology, forKey: .phrasePhonology) }
            if version >= 14 {
                try fields.encode(variationRules.mapValues { $0.sorted { $0.precedesForEncoding($1) } }, forKey: .variationRules)
            }
            if version >= 13 { try fields.encode(sequenceRules, forKey: .sequenceRules) }
            if version >= 12 { try fields.encode(processStages, forKey: .processStages) }
            if version >= 11 { try fields.encode(surfaceProfiles, forKey: .surfaceProfiles) }
            if version >= 7 { try fields.encode(syllablePatterns.patternsForEncoding, forKey: .syllablePatterns) }
            if version >= 9 { try fields.encode(syllabificationPreference, forKey: .syllabificationPreference) }
            if version >= 6 { try fields.encode(toneIDs.sorted(), forKey: .toneIDs) }
            if version >= 8 {
                try fields.encode(moraicAnalysis, forKey: .moraicAnalysis)
                try fields.encode(primaryStressRule, forKey: .primaryStressRule)
                try fields.encode(weightCriterion, forKey: .weightCriterion)
            }
        }
    }

    var minimumSchemaVersion: Int {
        let phraseVersion = phrasePhonology?.minimumSchemaVersion ?? 0
        let ruleVersion = max(phraseVersion, nonlocalRules.isEmpty ? 0 : 22)
        if ruleVersion >= 19 { return ruleVersion }
        if alternatingSecondaryStress || primaryStressRule?.requiresExpandedSchema == true { return 18 }
        if !grammaticalRules.isEmpty { return 17 }
        if !forbiddenJunctures.isEmpty { return 16 }
        if phrasePhonology != nil { return 15 }
        if !variationRules.isEmpty { return 14 }
        if !sequenceRules.isEmpty { return 13 }
        if requiresCompleteWord { return 12 }
        if !surfaceProfiles.isEmpty { return 11 }
        let inventoryUsesTimingSchema = phonemes.values.contains { phoneme in
            if phoneme.nasality == .unspecified || phoneme.phonation == .unspecified { return true }
            switch phoneme.kind {
            case let .consonant(consonant): return !consonant.gestureTiming.isEmpty
            case .vowel: return false
            }
        }
        if inventoryUsesTimingSchema
            || phonemeClasses.values.contains(where: { $0.predicates.contains(where: \.requiresTimingSchema) })
            || syllablePatterns.values.joined().joined().contains(where: \.requiresTimingSchema)
            || containsRuleCondition(where: \.requiresTimingSchema) { return 10 }
        if syllabificationPreference != .unranked { return 9 }
        if moraicAnalysis != nil || primaryStressRule != nil || weightCriterion != nil { return 8 }
        if containsRuleCondition(where: \.testsExactStress) { return 8 }
        if !syllablePatterns.isEmpty { return 7 }
        if !toneIDs.isEmpty { return 6 }
        if !phonemeClasses.isEmpty || phonemeRules.values.contains(where: { $0.contains(where: \.requiresClassSchema) }) { return 5 }
        let usesUnspecifiedAspiration = phonemes.values.contains { phoneme in
            switch phoneme.kind {
            case let .consonant(consonant): consonant.aspiration == .unspecified
            case .vowel: false
            }
        }
        return usesUnspecifiedAspiration ? 4 : 3
    }

    func resolveSegments(in syllables: [Syllable]) throws -> [Phoneme] {
        let ids = syllables.lazy.flatMap { [$0.onset, $0.nucleus, $0.coda].joined() }
        return try ids.map { id in
            guard let phoneme = phonemes[id] else {
                throw SyllableRealization.ValidationError(unknownPhonemeID: id)
            }
            return phoneme
        }
    }
}

private extension Phonology {
    private static func decodeRuleGroups<Rule: Hashable & Decodable>(
        _ type: Rule.Type, key: CodingKeys, fields: KeyedDecodingContainer<CodingKeys>,
        decode: @escaping (String, Decoder) throws -> Rule
    ) throws -> [String: Set<Rule>] {
        let groups = try fields.nestedContainer(keyedBy: FieldName.self, forKey: key)
        return try groups.allKeys.reduce(into: [:]) { result, target in
            do {
                let rules = try groups.decodeUniqueSet(of: type, forKey: target, duplicateDescription: "duplicate allophonic rule") {
                    try decode(target.stringValue, $0)
                }
                if rules.isEmpty { throw LanguageConfigurationError.emptyAllophonicRuleSet }
                result[target.stringValue] = rules
            } catch let error as LanguageConfigurationError {
                throw DecodingError.dataCorruptedError(forKey: target, in: groups, debugDescription: error.message)
            }
        }
    }

    static func outputTableError(
        _ table: [Phoneme.ID: Phone], members: Set<Phoneme.ID>, classID: PhonemeClass.ID
    ) -> LanguageConfigurationError? {
        let missing = members.subtracting(table.keys).sorted()
        let extra = Set(table.keys).subtracting(members).sorted()
        if missing.isEmpty && extra.isEmpty { return nil }
        return .classOutputMismatch(classID: classID, missing: missing, extra: extra)
    }

    func containsRuleCondition(where predicate: (AllophonicRule.Condition) -> Bool) -> Bool {
        phonemeRules.values.joined().contains { $0.conditions.contains(where: predicate) }
            || classRules.values.joined().contains { $0.conditions.contains(where: predicate) }
    }

    var licensedSyllableContexts: LicensedSyllableContexts? {
        syllablePatterns.isEmpty ? nil : LicensedSyllableContexts(self)
    }

    func realize(
        _ syllable: Syllable, startingAt start: Int, in segments: [Phoneme], wordEdgesKnown: Bool,
        contexts: [LicensedSyllableContexts.Margins]? = nil, atWordEnd transform: ((PhoneRealization) -> PhoneRealization)? = nil
    ) throws -> SyllableRealization {
        let onsetEnd = start + syllable.onset.count
        let nucleusEnd = onsetEnd + syllable.nucleus.count
        let syllableEnd = nucleusEnd + syllable.coda.count

        func realizeConstituent(_ constituent: Syllable.Constituent, in indices: Range<Int>) throws -> [PhoneRealization] {
            try indices.map { index in
                let id = segments[index].id
                let context = RealizationContext(
                    classes: phonemeClasses, constituent: constituent, contexts: contexts, index: index, inventory: phonemes,
                    onset: start..<onsetEnd, segments: segments, stress: syllable.stress,
                    syllable: start..<syllableEnd, wordEdgesKnown: wordEdgesKnown
                )
                let edgeTransform = index == syllableEnd - 1 ? transform : nil
                if let profile = surfaceProfiles[id] { return try context.realize(profile, atWordEnd: edgeTransform) }
                guard let ruleSet = allophonicRules[id] else { return .unmapped }
                if let edgeTransform {
                    return .shared(context.completions(of: ruleSet, atWordEnd: edgeTransform))
                }
                return context.realize(ruleSet)
            }
        }

        let onset = try realizeConstituent(.onset, in: start..<onsetEnd)
        let nucleus = try realizeConstituent(.nucleus, in: onsetEnd..<nucleusEnd)
        let coda = try realizeConstituent(.coda, in: nucleusEnd..<syllableEnd)
        return SyllableRealization(coda: coda, nucleus: nucleus, onset: onset)
    }

    func stagesRead(by rule: AllophonicRule.FeatureChange) -> Set<ProcessStage.ID?> {
        guard let index = processStages.firstIndex(where: { $0.id == rule.stageID }),
              processStages[index].input == .previousStage else { return [] }
        // Unassigned rules run together before the first named stage.
        return Set([nil] + processStages[..<index].map(\.id))
    }

    func unreachableReason(
        for conditions: Set<AllophonicRule.Condition>, trigger: SegmentSearch? = nil, after stages: Set<ProcessStage.ID?> = []
    ) -> String? {
        if !AllophonicRule.StressLevel.allCases.contains(where: { level in conditions.allSatisfy { $0.admits(stress: level) } }) {
            return "no syllable stress satisfies all stress conditions"
        }
        var constituents: Set<Syllable.Constituent> = []
        var tests: [AllophonicRule.Neighbour.Direction: [AllophonicRule.NeighbourMatch]] = [:]
        let firstInOnset = conditions.contains(.firstInOnset)
        if firstInOnset || trigger?.domain == .sameOnset { constituents.insert(.onset) }
        let hasPrecedingSyllableNeighbour = conditions.contains { condition in
            switch condition {
            case let .neighbour(neighbour, _): neighbour.direction == .previous && neighbour.domain != .samePhonologicalWord
            default: false
            }
        }
        conditions.forEach { condition in
            switch condition {
            case let .inConstituent(part): constituents.insert(part)
            case let .neighbour(neighbour, test):
                if neighbour.domain == .sameOnset { constituents.insert(.onset) }
                tests[neighbour.direction, default: []].append(test)
            default: break
            }
        }
        if constituents.count > 1 {
            let names = constituents.map(\.rawValue).sorted().joined(separator: ", ")
            return "the target would have to belong to multiple constituents (\(names))"
        }
        let searchesEarlierInSyllable = trigger?.direction == .previous && trigger?.domain != .samePhonologicalWord
        if firstInOnset && (hasPrecedingSyllableNeighbour || searchesEarlierInSyllable) {
            return "the first segment of an onset cannot have an earlier segment in its syllable"
        }
        if conditions.contains(.atWordEdge(.start)) {
            if constituents.contains(.coda) { return "a coda follows a nucleus and cannot begin a word" }
            if tests[.previous] != nil { return "a word-initial segment cannot have a preceding neighbour in the word" }
            if trigger?.direction == .previous { return "a word-initial segment cannot search earlier in the word" }
        }
        if conditions.contains(.atWordEdge(.end)) {
            if constituents.contains(.onset) { return "an onset precedes a nucleus and cannot end a word" }
            if tests[.next] != nil { return "a word-final segment cannot have a following neighbour in the word" }
            if trigger?.direction == .next { return "a word-final segment cannot search later in the word" }
        }
        // Selectors with the same direction always refer to the same adjacent occurrence when they match.
        let impossibleNeighbour = [AllophonicRule.Neighbour.Direction.previous, .next].first { direction in
            guard let required = tests[direction] else { return false }
            return !phonemes.values.contains { candidate in
                required.allSatisfy { unresolvedPredicates(for: $0, on: candidate, after: stages) != nil }
            }
        }
        if let direction = impossibleNeighbour {
            return "no inventory phoneme satisfies all tests on the \(direction.rawValue) neighbour"
        }

        guard let trigger else { return nil }
        let hasUnblockedDonor = phonemes.values.contains { candidate in
            guard let eligibility = unresolvedPredicates(for: trigger.eligible, on: candidate, after: stages) else { return false }
            // If eligibility implies a blocker, the search stops before selecting this occurrence.
            return !trigger.blockers.contains { blocker in
                unresolvedPredicates(for: blocker, on: candidate, after: stages)?.isSubset(of: eligibility) == true
            }
        }
        return hasUnblockedDonor ? nil : "no inventory phoneme can be selected as an unblocked trigger"
    }

    /// A nil result rules out this candidate. Otherwise only the returned predicates still depend on earlier writes.
    func unresolvedPredicates(
        for match: Phoneme.Match, on candidate: Phoneme, after stages: Set<ProcessStage.ID?>
    ) -> Set<Phoneme.Test>? {
        if stages.isEmpty { return match.matches(candidate, classes: phonemeClasses) ? [] : nil }
        let predicates: Set<Phoneme.Test>
        switch match {
        case let .id(id): return candidate.id == id ? [] : nil
        case let .feature(test): predicates = [test]
        case let .memberOf(id):
            guard let definition = phonemeClasses[id] else { return nil }
            predicates = definition.predicates
        }

        let writes = surfaceProfiles[candidate.id]?.rules
        let unresolved = predicates.filter { predicate in
            guard let feature = predicate.changeableFeature else { return false }
            return writes?.contains { stages.contains($0.stageID) && $0.operation.feature == feature } == true
        }
        return predicates.subtracting(unresolved).allSatisfy { $0.matches(candidate) } ? unresolved : nil
    }

    func wordLocalPhones(phonologicalWord syllables: PhonologicalWord) throws -> [SyllableRealization] {
        if syllables.isEmpty { throw EmptyPhonologicalWordError() }
        if !sequenceRules.isEmpty { return try alignedRealization(phonologicalWord: syllables, includingProsody: false).trace.syllables }
        if requiresCompleteWord { return try wordLocalTrace(phonologicalWord: syllables).trace.syllables }
        let segments = try resolveSegments(in: syllables)
        var start = 0
        return try syllables.map { syllable in
            let result = try realize(syllable, startingAt: start, in: segments, wordEdgesKnown: true)
            start += syllable.onset.count + syllable.nucleus.count + syllable.coda.count
            return result
        }
    }
}

/// Retain the original reference paths while the string-keyed dictionary decodes its literal target IDs.
private struct AuthoredSurfaceProfile: Decodable {
    let profile: SurfaceProfile
    let references: [(reference: SurfaceRuleReference, path: [CodingKey])]

    init(from decoder: Decoder) throws {
        var references: [(SurfaceRuleReference, [CodingKey])] = []
        profile = try SurfaceProfile(from: decoder) { reference, path in references.append((reference, path)) }
        self.references = references
    }

    func validated(
        in inventory: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass], stageIDs: Set<ProcessStage.ID>
    ) throws -> SurfaceProfile {
        try references.forEach { reference, path in
            if let reason = reference.invalidReason(in: inventory, classes: classes, stageIDs: stageIDs) {
                throw DecodingError.dataCorrupted(.init(codingPath: path, debugDescription: reason))
            }
        }
        return profile
    }
}

/// A copy from beyond the supplied syllable, guarded by tests on that same donor.
struct ExternalDonorRead: Hashable {
    let feature: SurfaceFeature
    let requiredMatches: Set<Phoneme.Match>
}

struct RealizationContext {
    let classes: [PhonemeClass.ID: PhonemeClass]
    let constituent: Syllable.Constituent
    let contexts: [LicensedSyllableContexts.Margins]?
    let index: Int
    let inventory: [Phoneme.ID: Phoneme]
    let onset: Range<Int>
    let segments: [Phoneme]
    let stress: Syllable.Stress
    let syllable: Range<Int>
    let wordEdgesKnown: Bool
}

/// The narrowest shared domain on each side determines all available neighbour selectors.
struct SegmentPosition {
    let constituent: Syllable.Constituent
    let nextDomain: AllophonicRule.Neighbour.Domain
    let previousDomain: AllophonicRule.Neighbour.Domain
}

private struct NeighbourSignature: Hashable {
    let matchingTests: Set<AllophonicRule.NeighbourMatch>
    let values: Set<SurfaceFeatureValue>
}

extension Collection where Element == Phoneme {
    /// Keep one candidate per observable combination of predicate matches and donor values.
    func representatives(
        for tests: Set<AllophonicRule.NeighbourMatch>, copying reads: Set<ExternalDonorRead> = [],
        classes: [PhonemeClass.ID: PhonemeClass]
    ) -> [Phoneme] {
        if tests.isEmpty && reads.isEmpty { return Array(prefix(1)) }
        var signatures: Set<NeighbourSignature> = []
        return filter { phoneme in
            let matches = tests.filter { $0.matches(phoneme, classes: classes) }
            let features = Set(reads.compactMap { $0.requiredMatches.isSubset(of: matches) ? $0.feature : nil })
            let values = Set(features.compactMap(SurfaceSegment(phoneme).value(for:)))
            // Both an inapplicable and an unspecified copy identify the individual donor in the error.
            if values.count != features.count || values.contains(where: { !$0.isConcrete }) { return true }
            return signatures.insert(NeighbourSignature(matchingTests: matches, values: values)).inserted
        }
    }
}

extension RealizationContext {
    /// Keep distinct outcomes for phrase processing. For a fragment, the transform
    /// applies only to the same completions that supplied a licensed word end.
    func completions(of ruleSet: AllophonicRuleSet, atWordEnd transform: ((PhoneRealization) -> PhoneRealization)? = nil) -> [PhoneRealization] {
        let conditions = Set(ruleSet.rules.flatMap(\.conditions)).union(ruleSet.variations.flatMap(\.conditions))
        var outcomes: [PhoneRealization] = []
        _ = allCompletions(of: conditions, observingWordEnd: transform != nil) { position, previous, next, stress in
            let match = selection(in: ruleSet, at: position, previous: previous, next: next, stress: stress)
            let outcome: PhoneRealization = switch match.kind {
            case .conflict: .ambiguous(match.phones.sorted { $0.id < $1.id })
            case .licensedVariation: .variants(match.phones.sorted { $0.id < $1.id })
            case .singleOrUnmapped: match.phones.first.map(PhoneRealization.realized) ?? .unmapped
            }
            let surface = next == nil ? transform?(outcome) ?? outcome : outcome
            if !outcomes.contains(surface) { outcomes.append(surface) }
            return true
        }
        return outcomes
    }

    func realize(_ ruleSet: AllophonicRuleSet) -> PhoneRealization {
        let conditions = Set(ruleSet.rules.flatMap(\.conditions)).union(ruleSet.variations.flatMap(\.conditions))
        var kind: SelectionKind?
        var shared: Set<Phone> = []
        let agree = allCompletions(of: conditions) { position, previous, next, stress in
            let match = selection(in: ruleSet, at: position, previous: previous, next: next, stress: stress)
            guard let firstKind = kind else {
                kind = match.kind
                shared = match.phones
                return true
            }
            if match.kind != firstKind { return false }
            if firstKind == .conflict {
                shared.formIntersection(match.phones)
                return shared.count >= 2
            }
            return shared == match.phones
        }

        if !agree { return .undetermined }
        switch kind {
        case .conflict: return .ambiguous(shared.sorted { $0.id < $1.id })
        case .licensedVariation: return .variants(shared.sorted { $0.id < $1.id })
        case .singleOrUnmapped, nil: return shared.first.map(PhoneRealization.realized) ?? .unmapped
        }
    }
}

extension Set where Element == AllophonicRule.Condition {
    /// Only distinct outcomes for the tests in this rule set need a witness.
    var representativeStressLevels: [AllophonicRule.StressLevel] {
        if contains(where: \.testsExactStress) { return AllophonicRule.StressLevel.allCases }
        return contains(.inStressedSyllable) ? [.primary, .unstressed] : [.unstressed]
    }
}

private extension RealizationContext {
    enum SelectionKind {
        case conflict, licensedVariation, singleOrUnmapped
    }

    func allCompletions(
        of conditions: Set<AllophonicRule.Condition>, externalCopies: [AllophonicRule.Neighbour.Direction: Set<ExternalDonorRead>] = [:],
        observingWordEnd: Bool = false,
        satisfy: (SegmentPosition, Phoneme?, Phoneme?, AllophonicRule.StressLevel) -> Bool
    ) -> Bool {
        let position = SegmentPosition(
            constituent: constituent, nextDomain: domain(at: index + 1), previousDomain: domain(at: index - 1)
        )
        let stresses: [AllophonicRule.StressLevel] = switch stress {
        case .primary: [.primary]
        case .secondary: [.secondary]
        case .unstressed: [.unstressed]
        case .unannotated: conditions.representativeStressLevels
        }
        func check(_ margins: LicensedSyllableContexts.Margins?) -> Bool {
            let previous = neighbours(.previous, conditions: conditions, copying: externalCopies[.previous] ?? [], margin: margins?.previous)
            let next = neighbours(.next, conditions: conditions, copying: externalCopies[.next] ?? [],
                                  margin: margins?.next, observingEdge: observingWordEnd)
            return previous.allSatisfy { before in
                next.allSatisfy { after in
                    stresses.allSatisfy { satisfy(position, before, after, $0) }
                }
            }
        }
        return contexts?.allSatisfy(check) ?? check(nil)
    }

    func domain(at adjacent: Int) -> AllophonicRule.Neighbour.Domain {
        if constituent == .onset && onset.contains(adjacent) { return .sameOnset }
        if syllable.contains(adjacent) { return .sameSyllable }
        return .samePhonologicalWord
    }

    /// A nil neighbour is a word boundary. A copy can distinguish donors with identical condition matches.
    func neighbours(
        _ direction: AllophonicRule.Neighbour.Direction, conditions: Set<AllophonicRule.Condition>, copying reads: Set<ExternalDonorRead>,
        margin: LicensedSyllableContexts.Neighbours?, observingEdge: Bool = false
    ) -> [Phoneme?] {
        let adjacent = direction == .previous ? index - 1 : index + 1
        if segments.indices.contains(adjacent) { return [segments[adjacent]] }
        if wordEdgesKnown { return [nil] }

        let tests = conditions.neighbourTests(direction, restrictedTo: .samePhonologicalWord)
        let edge: AllophonicRule.WordEdge = direction == .previous ? .start : .end
        if tests.isEmpty && !conditions.contains(.atWordEdge(edge)) && reads.isEmpty && !observingEdge { return [nil] }
        if let margin { return margin.choices(for: tests, copying: reads, classes: classes) }
        return [nil] + inventory.values.representatives(for: tests, copying: reads, classes: classes)
    }

    func realize(_ profile: SurfaceProfile, atWordEnd transform: ((PhoneRealization) -> PhoneRealization)?) throws -> PhoneRealization {
        let conditions = Set(profile.rules.flatMap(\.conditions))
        let externalCopies = profile.rules.reduce(into: [AllophonicRule.Neighbour.Direction: Set<ExternalDonorRead>]()) { copies, rule in
            switch rule.operation {
            case let .copy(feature, from: selector) where selector.domain == .samePhonologicalWord:
                // A boundary or same-syllable requirement on this side precludes reading an external donor.
                let edge: AllophonicRule.WordEdge = selector.direction == .previous ? .start : .end
                let excludesExternal = rule.conditions.contains { condition in
                    switch condition {
                    case let .neighbour(other, _): other.direction == selector.direction && other.domain != .samePhonologicalWord
                    default: condition == .atWordEdge(edge)
                    }
                }
                if excludesExternal { return }
                let tests = rule.conditions.neighbourTests(selector.direction)
                copies[selector.direction, default: []].insert(ExternalDonorRead(feature: feature, requiredMatches: tests))
            default: break
            }
        }

        var first: Result<PhoneRealization, SurfaceRealizationError>?
        let agree = allCompletions(of: conditions, externalCopies: externalCopies, observingWordEnd: transform != nil) { position, previous, next, stress in
            let operations = profile.rules.compactMap { rule in
                position.matches(rule.conditions, previous: previous, next: next, stress: stress, classes: classes) ? rule.operation : nil
            }
            let outcome = Result { () throws(SurfaceRealizationError) -> PhoneRealization in
                let phone = try SurfaceSegment.realize(target: segments[index], index: index, operations: operations, profile: profile) {
                    position.neighbour($0, previous: previous, next: next)
                }
                let local = PhoneRealization.realized(phone)
                return next == nil ? transform?(local) ?? local : local
            }
            if let first { return first == outcome }
            first = outcome
            return true
        }
        guard agree, let first else { return .undetermined }
        return try first.get()
    }

    func selection(
        in ruleSet: AllophonicRuleSet, at position: SegmentPosition, previous: Phoneme?, next: Phoneme?, stress: AllophonicRule.StressLevel
    ) -> (phones: Set<Phone>, kind: SelectionKind) {
        func matches(_ conditions: Set<AllophonicRule.Condition>) -> Bool {
            position.matches(conditions, previous: previous, next: next, stress: stress, classes: classes)
        }
        let fixed = Set(ruleSet.rules.compactMap { matches($0.conditions) ? $0.output : nil })
        let variations = ruleSet.variations.compactMap { matches($0.conditions) ? $0.outputs : nil }
        guard let first = variations.first else {
            if fixed.isEmpty, let elsewhere = ruleSet.elsewhere { return ([elsewhere], .singleOrUnmapped) }
            return (fixed, fixed.count > 1 ? .conflict : .singleOrUnmapped)
        }
        if fixed.isEmpty && variations.dropFirst().allSatisfy({ $0 == first }) { return (first, .licensedVariation) }
        return (variations.reduce(into: fixed) { $0.formUnion($1) }, .conflict)
    }
}

extension SegmentPosition {
    /// Every syllable has a nucleus. An onset must have a following segment in its syllable,
    /// and a coda must have a preceding one. Nuclei and margins may each span several segments.
    static var all: [Self] {
        func positions(
            _ constituent: Syllable.Constituent,
            previous: [AllophonicRule.Neighbour.Domain], next: [AllophonicRule.Neighbour.Domain]
        ) -> [Self] {
            previous.flatMap { before in
                next.map { after in Self(constituent: constituent, nextDomain: after, previousDomain: before) }
            }
        }
        let syllableOrWord: [AllophonicRule.Neighbour.Domain] = [.sameSyllable, .samePhonologicalWord]
        return positions(.onset, previous: [.samePhonologicalWord, .sameOnset], next: [.sameOnset, .sameSyllable])
            + positions(.nucleus, previous: syllableOrWord, next: syllableOrWord)
            + positions(.coda, previous: [.sameSyllable], next: syllableOrWord)
    }

    func matches(
        _ conditions: Set<AllophonicRule.Condition>, previous: Phoneme?, next: Phoneme?,
        stress: AllophonicRule.StressLevel, classes: [PhonemeClass.ID: PhonemeClass]
    ) -> Bool {
        conditions.allSatisfy { condition in
            switch condition {
            case .atWordEdge(.end): return next == nil
            case .atWordEdge(.start): return previous == nil
            case .firstInOnset: return constituent == .onset && previousDomain != .sameOnset
            case let .inConstituent(required): return constituent == required
            case .inStressedSyllable, .stress: return condition.admits(stress: stress)
            case let .neighbour(selector, test):
                return neighbour(selector, previous: previous, next: next).map { test.matches($0, classes: classes) } ?? false
            }
        }
    }

    func neighbour(_ selector: AllophonicRule.Neighbour, previous: Phoneme?, next: Phoneme?) -> Phoneme? {
        let domain = selector.direction == .previous ? previousDomain : nextDomain
        switch selector.domain {
        case .sameOnset where domain != .sameOnset: return nil
        case .sameSyllable where domain == .samePhonologicalWord: return nil
        case .sameOnset, .sameSyllable, .samePhonologicalWord: return selector.direction == .previous ? previous : next
        }
    }
}

private extension AllophonicRule.Condition {
    func admits(stress: AllophonicRule.StressLevel) -> Bool {
        switch self {
        case .inStressedSyllable: stress != .unstressed
        case let .stress(level): stress == level
        default: true
        }
    }

    var requiresTimingSchema: Bool {
        switch self {
        case let .neighbour(_, match): match.requiresTimingSchema
        default: false
        }
    }
}

private extension Phoneme.Match {
    var requiresTimingSchema: Bool {
        switch self {
        case let .feature(test): test.requiresTimingSchema
        case .id, .memberOf: false
        }
    }
}

extension Set where Element == AllophonicRule.Condition {
    func neighbourTests(
        _ direction: AllophonicRule.Neighbour.Direction, restrictedTo domain: AllophonicRule.Neighbour.Domain? = nil
    ) -> Set<AllophonicRule.NeighbourMatch> {
        Set<AllophonicRule.NeighbourMatch>(compactMap { condition in
            switch condition {
            case let .neighbour(selector, test) where selector.direction == direction && (domain == nil || selector.domain == domain):
                test
            default: nil
            }
        })
    }
}
