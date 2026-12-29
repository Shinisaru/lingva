extension GrammaticalCatalog {
    static let builtInDefinitions: Extension = {
        let definitions = BuiltInCatalogData.categories
        return .init(namespace: builtInNamespace, categories: definitions.map(\.definition),
                     values: definitions.flatMap(\.values), evidence: definitions.flatMap(\.evidence))
    }()
}

/// Curated comparisons from the approved C01b research tables in docs/project.
/// These definitions describe attested distinctions. A variety supplies the rules for using them.
private struct BuiltInCatalogData: Sendable {
    struct Value: Sendable {
        let claim: String
        let definition: String
        let id: String
        let language: String
        let locator: String
        let source: String

        init(_ id: String, _ definition: String, source: String, language: String, locator: String, claim: String? = nil) {
            self.claim = claim ?? definition
            self.definition = definition
            self.id = id
            self.language = language
            self.locator = locator
            self.source = source
        }
    }

    let definition: GrammaticalCatalog.CategoryDefinition
    let evidence: [GrammaticalCatalog.Evidence]
    let values: [GrammaticalCatalog.ValueDefinition]

    init(_ id: String, _ definition: String, values: [Value], categoryEvidence: [GrammaticalCatalog.Evidence] = []) {
        let key = GrammaticalCatalog.CategoryKey.builtIn(id)
        let evidenceKeys = values.map {
            GrammaticalCatalog.EvidenceKey(namespace: GrammaticalCatalog.builtInNamespace, id: "\(id)/\($0.id)")
        }
        self.definition = .init(key: key, definition: definition, evidence: evidenceKeys + categoryEvidence.map(\.key))
        self.evidence = zip(values, evidenceKeys).map { value, evidenceKey in
            .init(key: evidenceKey, source: value.source, language: value.language, claim: value.claim, locator: value.locator)
        } + categoryEvidence
        self.values = zip(values, evidenceKeys).map { value, evidenceKey in
            .init(key: key.builtInValue(value.id), definition: value.definition, evidence: [evidenceKey])
        }
    }
}

extension BuiltInCatalogData {
    static var categories: [Self] {
        [
            adjectiveInflection, anaphorType, animacy, aspect, caseMarking, clauseType, clusivity, definiteness,
            degree, deicticAnchor, deicticDistance, deicticElevation, direction, evidentiality, gender,
            groupComposition, honorificMarking, logophoricity, mirativity, mood, nominalState, number, obviation,
            person, polarity, realityStatus, relativeTime, specificity, switchReference, tense, transitivity,
            valencyChange, verbForm, voice
        ]
    }
}

private extension BuiltInCatalogData {
    static var adjectiveInflection: Self {
        .init("adjective-inflection", "The series of adjective forms selected by the grammatical context.", values: [
            .init("strong", "A form series selected in certain adjective contexts, such as a nominal without an article.",
                  source: "https://grammis.ids-mannheim.de/kontrastive-grammatik/3627",
                  language: "German", locator: "IDS, Flexion der Adjektive",
                  claim: "The series used in German mit frischem Mut without an article."),
            .init("weak", "A form series selected in certain adjective contexts, such as a nominal with an inflected article.",
                  source: "https://grammis.ids-mannheim.de/kontrastive-grammatik/3627",
                  language: "German", locator: "IDS, Flexion der Adjektive",
                  claim: "The series used after the inflected article in German mit dem frischen Mut."),
        ])
    }

    static var anaphorType: Self {
        .init("anaphor-type", "The relation expressed by a pronominal anaphor between participants and its antecedent.", values: [
            .init("reciprocal", "A pronominal form expressing a mutual relation among participants.",
                  source: wals(106), language: "English", locator: "WALS 106, §2.2",
                  claim: "Members of a group stand in a mutual relation in the selected use of each other."),
            .init("reflexive", "A pronominal form relating a participant to itself.",
                  source: wals(106), language: "English", locator: "WALS 106, §2.2",
                  claim: "A participant acts on itself in the selected use of themselves."),
        ])
    }

    static var animacy: Self {
        .init("animacy", "A classification by grammatical behavior associated with life or humanness.", values: [
            .init("animate", "The class typically including living beings.",
                  source: ud("Animacy"), language: "Czech", locator: "UD Animacy Anim",
                  claim: "The class typically including living beings, as in Czech masculine inflection."),
            .init("human", "The class prototypically reserved for humans where they receive distinct marking.",
                  source: ud("Animacy"), language: "Polish",
                  locator: "UD Animacy Hum"),
            .init("inanimate", "The contrasting class typically including objects.",
                  source: ud("Animacy"), language: "Czech and Polish", locator: "UD Animacy Inan",
                  claim: "The contrasting class typically including objects, as in Czech and Polish."),
            .init("nonhuman", "In a binary human contrast this can include objects. In the three-way Polish analysis it covers other animates.",
                  source: ud("Animacy"), language: "Polish", locator: "UD Animacy Nhum"),
        ])
    }

    static var aspect: Self {
        .init("aspect", "How a situation is viewed in its temporal development.", values: [
            .init("habitual", "Presents a situation as characteristic or customary.",
                  source: ud("Aspect"), language: "Irish", locator: "UD Aspect, Hab",
                  claim: "Presents a situation as characteristic or customary, as in Irish bíonn."),
            .init("imperfective", "Allows an internal view of a situation, including ongoing or habitual situations.",
                  source: wals(65), language: "Rendille",
                  locator: "WALS 65, example 1"),
            .init("iterative", "Marks repetitions within an activity.",
                  source: ud("Aspect"), language: "Hungarian", locator: "UD Aspect, Iter",
                  claim: "Marks repetitions within an activity, as in Hungarian ütöget for repeated hitting. Can be derivational."),
            .init("perfect", "Links a prior situation to its relevance at a reference time.",
                  source: wals(68), language: "English", locator: "WALS 68 §1",
                  claim: "Links a prior situation to its relevance at a reference time, as in English has read. Distinct from perfective."),
            .init("perfective", "Presents the situation as a whole.",
                  source: wals(65), language: "Rendille",
                  locator: "WALS 65, example 1"),
            .init("progressive", "Presents an event in progress.",
                  source: ud("Aspect"), language: "Turkish", locator: "UD Aspect, Prog",
                  claim: "Presents an event in progress, as in Turkish gidiyor."),
            .init("prospective", "Presents an expected event relative to an earlier viewpoint. One analysis of Basque -ko.",
                  source: ud("Aspect"), language: "Basque", locator: "UD Aspect, Prosp"),
        ])
    }

    static var caseMarking: Self {
        .init("case", "The grammatical relation of a nominal expression to its surroundings.", values: [
            .init("abessive", "Absence.",
                  source: ud("Case"), language: "Finnish", locator: "UD Case Abe",
                  claim: "Absence, as in Finnish rahatta ‘without money’."),
            .init("ablative", "Marks motion away from a source.",
                  source: ud("Case"), language: "Finnish", locator: "Case, Abl"),
            .init("absolutive", "Groups the intransitive subject with the transitive object in an ergative–absolutive pattern.",
                  source: ud("Case"), language: "Basque", locator: "Case, Abs"),
            .init("accusative", "Marks the transitive object in a nominative–accusative pattern.",
                  source: ud("Case"), language: "Czech", locator: "Case, Acc"),
            .init("adessive", "At or near something. Finnish also permits surfaces.",
                  source: ud("Case"), language: "Finnish", locator: "UD Case Ade"),
            .init("allative", "Marks motion toward a goal.",
                  source: ud("Case"), language: "Hungarian", locator: "Case, All"),
            .init("benefactive", "Marks a beneficiary.",
                  source: ud("Case"), language: "Basque", locator: "UD Case Ben",
                  claim: "Beneficiary in the Basque example."),
            .init("causal-final", "Cause or purpose.",
                  source: ud("Case"), language: "Hungarian", locator: "UD Case Cau",
                  claim: "Cause or purpose, as in Hungarian tejért."),
            .init("comitative", "Marks an accompanying participant.",
                  source: ud("Case"), language: "Estonian", locator: "Case, Com"),
            .init("comparative", "Marks the standard of comparison.",
                  source: ud("Case"), language: "Marathi", locator: "UD Case Cmp",
                  claim: "Standard of comparison in the Marathi analysis."),
            .init("considerative", "Item exchanged.",
                  source: ud("Case"), language: "Warlpiri", locator: "UD Case Cns",
                  claim: "Item exchanged, such as food in Warlpiri miyiwanawana."),
            .init("dative", "Commonly marks a recipient.",
                  source: ud("Case"), language: "German", locator: "Case, Dat"),
            .init("delative", "Off a surface.",
                  source: ud("Case"), language: "Hungarian", locator: "UD Case Del",
                  claim: "Off a surface, as in Hungarian asztalról."),
            .init("distributive", "Distribution over members or intervals.",
                  source: ud("Case"), language: "Hungarian", locator: "UD Case Dis",
                  claim: "Distribution over members or intervals, like Hungarian hetenként."),
            .init("elative", "Motion from inside.",
                  source: ud("Case"), language: "Finnish", locator: "UD Case Ela",
                  claim: "Motion from inside, as in Finnish talosta."),
            .init("equative", "Marks the standard of likeness.",
                  source: ud("Case"), language: "Turkish", locator: "UD Case Equ",
                  claim: "Standard of likeness in the Turkish analysis."),
            .init("ergative", "Marks the transitive subject in an ergative–absolutive pattern.",
                  source: ud("Case"), language: "Basque", locator: "Case, Erg"),
            .init("essive", "Temporary role or state.",
                  source: ud("Case"), language: "Finnish", locator: "UD Case Ess",
                  claim: "Temporary role or state, as in Finnish lapsena."),
            .init("genitive", "Marks a nominal dependent such as a possessor.",
                  source: ud("Case"), language: "Czech", locator: "Case, Gen"),
            .init("illative", "Motion into an interior.",
                  source: ud("Case"), language: "Finnish", locator: "UD Case Ill",
                  claim: "Motion into an interior, as in Finnish taloon."),
            .init("inessive", "Interior location.",
                  source: ud("Case"), language: "Finnish", locator: "UD Case Ine",
                  claim: "Interior location, as in Finnish talossa."),
            .init("instrumental", "Marks the means used.",
                  source: ud("Case"), language: "Czech", locator: "Case, Ins"),
            .init("lative", "Marks direction toward a target.",
                  source: ud("Case"), language: "Basque", locator: "UD Case Lat",
                  claim: "Direction toward a target in the Basque analysis."),
            .init("locative", "Marks location.",
                  source: ud("Case"), language: "Czech", locator: "Case, Loc"),
            .init("nominative", "Typically marks subjects in a nominative–accusative pattern.",
                  source: ud("Case"), language: "Czech", locator: "Case, Nom"),
            .init("partitive", "Unbounded quantity or a Finnish nominal after a numeral.",
                  source: ud("Case"), language: "Finnish", locator: "UD Case Par"),
            .init("perlative", "Path followed.",
                  source: ud("Case"), language: "Warlpiri", locator: "UD Case Per",
                  claim: "Path followed, as in Warlpiri yurutuwana."),
            .init("subelative", "From beneath a reference object in Lezgian.",
                  source: ud("Case"), language: "Lezgian", locator: "UD Case Sbe"),
            .init("subessive", "Below a reference object in Lezgian.",
                  source: ud("Case"), language: "Lezgian", locator: "UD Case Sub"),
            .init("sublative", "Toward a lower location in Northeast Caucasian terminology.",
                  source: ud("Case"), language: "Northeast Caucasian descriptions", locator: "UD Case Sbl"),
            .init("superessive", "On a surface.",
                  source: ud("Case"), language: "Hungarian", locator: "UD Case Sup",
                  claim: "On a surface, as in Hungarian asztalon."),
            .init("superlative", "Marks motion onto a surface.",
                  source: ud("Case"), language: "Dargwa", locator: "UD Case Spl",
                  claim: "Onto a surface in the Dargwa analysis."),
            .init("temporal", "Event time.",
                  source: ud("Case"), language: "Hungarian", locator: "UD Case Tem",
                  claim: "Event time, as in Hungarian éjfélkor ‘at midnight’."),
            .init("terminative", "Spatial or temporal limit.",
                  source: ud("Case"), language: "Estonian", locator: "UD Case Ter",
                  claim: "Spatial or temporal limit, as in Estonian jõeni."),
            .init("translative", "Result of a change.",
                  source: ud("Case"), language: "Finnish", locator: "UD Case Tra",
                  claim: "Result of a change, as in Finnish pitkäksi."),
            .init("vocative", "Marks direct address.",
                  source: ud("Case"), language: "Czech", locator: "Case, Voc"),
        ])
    }

    static var clauseType: Self {
        .init("clause-type", "The grammatical form of a clause, which can be described independently of its communicative intent.", values: [
            .init("declarative", "The construction typically used for assertions, including English subject-before-verb clauses.",
                  source: "https://dictionary.cambridge.org/grammar/british-grammar/clause",
                  language: "English", locator: "Cambridge, clause types"),
            .init("exclamative", "A construction such as the English exclamative with initial what and a noun phrase.",
                  source: "https://dictionary.cambridge.org/grammar/british-grammar/clause",
                  language: "English", locator: "Cambridge, clause types"),
            .init("imperative", "A directive clause pattern.",
                  source: "https://dictionary.cambridge.org/grammar/british-grammar/clause",
                  language: "English", locator: "Cambridge, clause types",
                  claim: "A directive clause pattern, as in an English clause beginning with a base-form verb."),
            .init("interrogative", "A construction associated with questions. Maybrat can mark a polar question with a final particle.",
                  source: wals(116), language: "Maybrat", locator: "WALS 116, example 1"),
        ])
    }

    static var clusivity: Self {
        .init("clusivity", "Whether a speaker-containing group includes the addressee.", values: [
            .init("exclusive", "Excludes the addressee from the speaker-containing group.",
                  source: wals(39), language: "Lavukaleve", locator: "Chapter 39, §1.5, example 4",
                  claim: "The exclusive pronoun distinguishes el in the dual and e in the plural."),
            .init("inclusive", "Includes the addressee in the speaker-containing group.",
                  source: wals(39), language: "Lavukaleve", locator: "Chapter 39, §1.5, example 4",
                  claim: "The inclusive pronoun distinguishes mel in the dual and me in the plural."),
        ])
    }

    static var definiteness: Self {
        .init("definiteness", "How an expression presents the identifiability of its referent.", values: [
            .init("definite", "Presents a referent as identifiable in context.",
                  source: ud("Definite"), language: "Arabic",
                  locator: "Definite, Def"),
            .init("indefinite", "Presents or introduces a referent without requiring that identification.",
                  source: ud("Definite"), language: "Arabic",
                  locator: "Definite, Ind"),
        ])
    }

    static var degree: Self {
        .init("degree", "Grammatical distinctions in how a property is evaluated relative to a standard or scale.", values: [
            .init("absolute-superlative", "Very high intensity without a stated comparison set.",
                  source: ud("Degree"), language: "Spanish", locator: "UD Degree Abs",
                  claim: "Very high intensity without a stated comparison set, as in Spanish guapísimo."),
            .init("comparative", "Marks that the degree differs from that of a comparison standard.",
                  source: ud("Degree"), language: "English", locator: "UD Degree Cmp",
                  claim: "The degree differs from that of a standard, as in younger."),
            .init("equative", "The property matches a standard.",
                  source: ud("Degree"), language: "Estonian", locator: "UD Degree Equ",
                  claim: "The property matches a standard, as in Estonian pikkune for matching height."),
            .init("positive", "Base degree expressing the property.",
                  source: ud("Degree"), language: "English", locator: "UD Degree Pos",
                  claim: "Base degree expressing the property, as in English young."),
            .init("superlative", "The property reaches an extreme in a comparison set.",
                  source: ud("Degree"), language: "English", locator: "UD Degree Sup",
                  claim: "The property reaches an extreme in a comparison set, as in youngest."),
        ])
    }

    static var deicticAnchor: Self {
        .init("deictic-anchor", "Whose position defines the point of reference for a demonstrative.", values: [
            .init("addressee", "Distance relative to the listener.",
                  source: wals(41), language: "Japanese", locator: "Diessel, WALS 41, table 3",
                  claim: "Distance relative to the listener, as in the spatial use of Japanese sono."),
            .init("both", "Distance relative to both participants.",
                  source: wals(41), language: "Japanese", locator: "Diessel, WALS 41, table 3",
                  claim: "Distance relative to both participants, as in Japanese ano for something distant from both."),
            .init("speaker", "Distance relative to the speaker.",
                  source: wals(41), language: "Japanese", locator: "Diessel, WALS 41, table 3",
                  claim: "Distance relative to the speaker, as in the spatial use of Japanese kono."),
        ])
    }

    static var deicticDistance: Self {
        .init("deictic-distance", "Distance of the referent from the selected point of reference.", values: [
            .init("distal", "Distant from the reference point.",
                  source: wals(41), language: "Hunzib", locator: "Diessel, WALS 41, table 2",
                  claim: "Distant from the reference point, as in Hunzib əg."),
            .init("medial", "At intermediate distance.",
                  source: wals(41), language: "Hunzib", locator: "Diessel, WALS 41, table 2",
                  claim: "At intermediate distance, as in Hunzib bəl."),
            .init("proximal", "Near the reference point.",
                  source: wals(41), language: "Hunzib", locator: "Diessel, WALS 41, table 2",
                  claim: "Near the reference point, as in Hunzib bəd."),
        ])
    }

    static var deicticElevation: Self {
        .init("deictic-elevation", "Height of the referent relative to the selected point of reference.", values: [
            .init("higher", "Above the reference point in the Andi demonstrative system.",
                  source: "https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2020.01712/full",
                  language: "Andi", locator: "Forker, table 5"),
            .init("level", "At the same height as the reference point.",
                  source: "https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2020.01712/full",
                  language: "Andi", locator: "Forker, table 5",
                  claim: "At the same height as the reference point in Andi."),
            .init("lower", "Below the reference point in Andi.",
                  source: "https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2020.01712/full",
                  language: "Andi", locator: "Forker, table 5"),
        ])
    }

    static var direction: Self {
        .init("direction", "Verbal marking of the actor and undergoer's relative positions in a local hierarchy.", values: [
            .init("direct", "The actor outranks the undergoer in the selected hierarchy.",
                  source: ud("Voice"), language: "Plains Cree", locator: "UD Voice, Dir, Plains Cree example",
                  claim: "In Niwīcihānānak, -ā- marks direct direction. The speaker's group helps the other participants."),
            .init("inverse", "The undergoer outranks the actor in the selected hierarchy.",
                  source: ud("Voice"), language: "Plains Cree", locator: "UD Voice, Inv, Plains Cree example",
                  claim: "In Niwīcihikonānak, -iko- marks inverse direction. The other participants help the speaker's group."),
        ])
    }

    static var evidentiality: Self {
        .init("evidentiality", "Grammatical marking of how information was acquired.", values: [
            .init("auditory", "Information obtained by hearing.",
                  source: wals(77), language: "Koasati", locator: "WALS 77, example 2",
                  claim: "Information obtained by hearing, as in Koasati -ha."),
            .init("direct", "Marks sensory access without specifying a sense.",
                  source: wals(77), language: "Kewa", locator: "WALS 77, example 4",
                  claim: "General sensory access, as in Kewa -ha, without requiring a named sense."),
            .init("indirect", "Indirect access without specifying report or inference.",
                  source: wals(77), language: "Dutch", locator: "WALS 77, example 7",
                  claim: "Indirect access without specifying report or inference, as in the Dutch evidential use of moeten in this analysis."),
            .init("inferential", "Conclusion drawn from evidence.",
                  source: wals(77), language: "Khalkha", locator: "WALS 77, example 5",
                  claim: "Conclusion drawn from evidence, as in Khalkha biz."),
            .init("nonvisual-sensory", "Marks sensory access other than sight.",
                  source: wals(77), language: "Tuyuca", locator: "WALS 77, example 3",
                  claim: "Sensory access other than sight. Tuyuca covers hearing a motor and feeling pain."),
            .init("reportative", "Information attributed to another source.",
                  source: wals(77), language: "Lezgian", locator: "WALS 77, example 6",
                  claim: "Information attributed to another source, as in Lezgian -lda."),
            .init("visual", "Information obtained by sight.",
                  source: wals(77), language: "Fasu", locator: "WALS 77, example 1",
                  claim: "Information obtained by sight, as in Fasu a-…-re."),
        ])
    }

    static var gender: Self {
        .init("gender", "Agreement-based noun classification, including systems with numbered noun classes.", values: [
            .init("common", "Groups nouns in contrast with neuter in a common–neuter system.",
                  source: ud("Gender"), language: "Swedish",
                  locator: "Gender, Com"),
            .init("feminine", "A noun class conventionally associated with female referents. It can include inanimate nouns.",
                  source: ud("Gender"), language: "German",
                  locator: "Gender, Fem"),
            .init("masculine", "A noun class conventionally associated with male referents. It can include inanimate nouns.",
                  source: ud("Gender"), language: "Czech",
                  locator: "Gender, Masc"),
            .init("neuter", "A noun class outside the masculine–feminine opposition.",
                  source: ud("Gender"), language: "Czech",
                  locator: "Gender, Neut"),
        ], categoryEvidence: [
            .init(key: .init(namespace: GrammaticalCatalog.builtInNamespace, id: "gender/agreement"),
                  source: wals(30), language: "Russian", claim: "Three noun classes condition different forms of the same verb.",
                  locator: "WALS 30, example 1"),
            .init(key: .init(namespace: GrammaticalCatalog.builtInNamespace, id: "gender/numbered-classes"),
                  source: ud("NounClass"), language: "Swahili",
                  claim: "Numbered noun classes can control agreement. Classes 9 and 10 show distinct agreement even when the noun is unchanged.",
                  locator: "List of noun classes in Swahili, Bantu9 and Bantu10"),
        ])
    }

    static var groupComposition: Self {
        .init("group-composition", "How a construction forms a group in relation to a named referent.", values: [
            .init("additive", "Members satisfy the same nominal description.",
                  source: wals(36), language: "Hungarian", locator: "WALS 36, ex. 3",
                  claim: "Members satisfy the same nominal description, as in Hungarian toll-ak for pens."),
            .init("associative", "A focal referent and associates.",
                  source: wals(36), language: "Hungarian", locator: "WALS 36, ex. 3",
                  claim: "A focal referent and associates, as in Hungarian Pál-ék. Avoid reading this as several people named Pál."),
        ])
    }

    static var honorificMarking: Self {
        .init("honorific-marking", "Grammatical marking of respect or familiarity in relation to a participant.", values: [
            .init("elevating", "Honors the person referred to.",
                  source: ud("Polite"), language: "Japanese", locator: "UD Polite, Elev",
                  claim: "Honors the person referred to, as in Japanese nasaru."),
            .init("formal", "Marks polite address or listener-directed speech.",
                  source: ud("Polite"), language: "Japanese", locator: "UD Polite, Form",
                  claim: "Polite address or speech directed to the listener. Japanese ikimasen contrasts with ikanai."),
            .init("humble", "Presents the speaker or an affiliated person humbly relative to another.",
                  source: ud("Polite"), language: "Japanese", locator: "UD Polite, Humb",
                  claim: "Presents the speaker or an affiliated person humbly relative to another, as in Japanese itasu."),
            .init("informal", "Marks familiar address where the grammar distinguishes it.",
                  source: ud("Polite"), language: "German", locator: "UD Polite, Infm",
                  claim: "The familiar member of a grammatical address contrast, as in German du gehst."),
        ])
    }

    static var logophoricity: Self {
        .init("logophoricity", "Pronominal marking associated with the perspective of a reported speaker or thinker.", values: [
            .init("logophoric", "A dedicated report form referring to the attitude holder.",
                  source: "https://semanticsarchive.net/Archive/DMxMDIxN/.The%20Interpretation%20of%20the%20Logophoric%20Pronoun%20in%20Ewe.pdf#page=2",
                  language: "Ewe", locator: "Pearson, exx. 1–4",
                  claim: "A dedicated report form referring to the attitude holder, as with Ewe yè."),
            .init("plain", "An ordinary pronoun in a system with a dedicated logophor.",
                  source: "https://semanticsarchive.net/Archive/DMxMDIxN/.The%20Interpretation%20of%20the%20Logophoric%20Pronoun%20in%20Ewe.pdf#page=2",
                  language: "Ewe", locator: "Pearson, exx. 1–4",
                  claim: "Ordinary pronoun in a system with a dedicated logophor. Ewe e can still refer to the reported speaker."),
        ])
    }

    static var mirativity: Self {
        .init("mirativity", "Grammatical marking of discovery or unexpected realization.", values: [
            .init("mirative", "Marks an unexpected realization. In Magar the affected perspective can belong to a story character.",
                  source: "https://sealang.net/archives/ltba/pdf/LTBA-30.2.151.pdf#page=28",
                  language: "Magar", locator: "Grunow-Hårsta, examples 62–63"),
        ])
    }

    static var mood: Self {
        .init("mood", "A grammatical contrast in how a proposition or directive is presented.", values: [
            .init("conditional", "A verb form used for contingent or hypothetical outcomes.",
                  source: ud("Mood"), language: "Czech", locator: "Mood, Cnd"),
            .init("desiderative", "Presents the subject’s desire to act.",
                  source: ud("Mood"), language: "Japanese", locator: "UD Mood, Des",
                  claim: "Presents the subject’s desire to act, as in Japanese tabetai."),
            .init("imperative", "A verb form used in directives.",
                  source: ud("Mood"), language: "Czech", locator: "Mood, Imp"),
            .init("indicative", "An ordinary verb form in many assertions.",
                  source: ud("Mood"), language: "Czech", locator: "Mood, Ind"),
            .init("jussive", "A form licensed in directives or other governed contexts.",
                  source: "https://corpus.quran.com/documentation/mood.jsp",
                  language: "Quranic Arabic", locator: "Quranic Arabic Corpus, 112:3",
                  claim: "A form licensed in directives or other governed contexts. Quranic Arabic also selects it after negative lam."),
            .init("necessitative", "Marks necessity or obligation.",
                  source: ud("Mood"), language: "Turkish", locator: "UD Mood, Nec",
                  claim: "Marks necessity or obligation, as in Turkish gitmeli."),
            .init("optative", "Expresses a wish or proposal, including Turkish gidelim in a suggestion.",
                  source: ud("Mood"), language: "Turkish", locator: "UD Mood, Opt"),
            .init("potential", "Presents ability or possibility.",
                  source: ud("Mood"), language: "Turkish", locator: "UD Mood, Pot",
                  claim: "Presents ability or possibility, as in Turkish gidebilir."),
            .init("purposive", "Presents the event as a goal.",
                  source: ud("Mood"), language: "Arabana", locator: "UD Mood, Prp",
                  claim: "Presents the event as a goal, as in Arabana manilhiku."),
            .init("quotative", "A mood marking reported content.",
                  source: ud("Mood"), language: "Estonian", locator: "UD Mood, Qot",
                  claim: "A mood marking reported content, as in Estonian tulevat. Some analyses treat the contrast as evidential."),
            .init("subjunctive", "A verb form licensed in contexts such as wishes or dependent clauses.",
                  source: ud("Mood"), language: "French", locator: "Mood, Sub"),
        ])
    }

    static var nominalState: Self {
        .init("nominal-state", "The form of the head noun selected by a nominal construction.", values: [
            .init("absolute", "Independent noun form without a construct dependent.",
                  source: "https://pluto.huji.ac.il/~edit/papers/Construct%20State%20EHLL.pdf#page=1",
                  language: "Modern Hebrew", locator: "Doron & Meir, exx. 1–3",
                  claim: "Independent noun form without a construct dependent, as in Modern Hebrew glima ‘gown’."),
            .init("construct", "Head form requiring an immediately following dependent in the cited construction.",
                  source: "https://pluto.huji.ac.il/~edit/papers/Construct%20State%20EHLL.pdf#page=1",
                  language: "Modern Hebrew", locator: "Doron & Meir, exx. 1–3",
                  claim: "Head form requiring an immediately following dependent in the cited construction, as in glimat ha-melex ‘the king’s gown’."),
        ])
    }

    static var number: Self {
        .init("number", "Grammatical distinctions in quantity.", values: [
            .init("augmented", "A group larger than the minimum. Hdi permits one or more extra participants. A separate unit-augmented contrast can narrow this range.",
                  source: "https://www.jcu.edu.au/__data/assets/pdf_file/0004/789700/Number-systems-in-grammar-Position-paper.pdf#page=9",
                  language: "Hdi", locator: "Aikhenvald §3, table 3"),
            .init("count-plural", "A distinct plural form licensed by a numeral. Bulgarian tri stola uses a different form from ordinary stolove.",
                  source: ud("Number"), language: "Bulgarian", locator: "UD Number Count"),
            .init("dual", "Distinguishes exactly two referents.",
                  source: wals(39), language: "Lavukaleve", locator: "Chapter 39, §1.5, example 4",
                  claim: "The forms el and mel each denote a group of two."),
            .init("general", "A specified number-neutral value. Uncertainty about number is a separate evidence state.",
                  source: "https://www.jcu.edu.au/__data/assets/pdf_file/0004/789700/Number-systems-in-grammar-Position-paper.pdf#page=4",
                  language: "Turkana", locator: "Aikhenvald §2, ex. 8",
                  claim: "An attested number-neutral form such as Turkana a-kwap. Unknown number remains a separate evidence state."),
            .init("greater-paucal", "An intermediate group larger than a paucal in the Sursurunga analysis. The boundary is locally defined.",
                  source: ud("Number"), language: "Sursurunga", locator: "UD Number Grpa"),
            .init("greater-plural", "A distinct form for large or exhaustive groups. Fula geseeli denotes many fields.",
                  source: ud("Number"), language: "Fula", locator: "UD Number Grpl"),
            .init("minimal", "The smallest participant set allowed by the person distinction.",
                  source: "https://openresearch-repository.anu.edu.au/server/api/core/bitstreams/3ad62b52-5e1c-415a-814f-1b120f07eb92/content#page=18",
                  language: "Äiwoo", locator: "Næss, table 2",
                  claim: "Smallest participant set allowed by the person distinction. Äiwoo iuji includes two people."),
            .init("paucal", "Distinguishes a relatively small group. The boundaries are locally defined.",
                  source: ud("Number"), language: "Warlpiri",
                  locator: "Number, Pauc"),
            .init("plural", "The general multiple category, with its range defined locally.",
                  source: wals(39), language: "English, Hmong Njua and Lavukaleve", locator: "Chapter 39, §§1.3 and 1.5",
                  claim: "English plural admits two in the pronoun comparison. Hmong Njua and Lavukaleve use plural for more than two."),
            .init("singular", "Typically denotes one referent.",
                  source: ud("Number"), language: "English",
                  locator: "Number, Sing"),
            .init("trial", "Distinguishes exactly three referents.",
                  source: ud("Number"), language: "Biak",
                  locator: "Number, Tri"),
            .init("unit-augmented", "One participant beyond the minimum for that person form.",
                  source: "https://openresearch-repository.anu.edu.au/server/api/core/bitstreams/3ad62b52-5e1c-415a-814f-1b120f07eb92/content#page=18",
                  language: "Äiwoo", locator: "Næss, table 2"),
        ])
    }

    static var obviation: Self {
        .init("obviation", "Distinctions in local prominence among third persons in a discourse or construction.", values: [
            .init("obviative", "A secondary third person.",
                  source: "https://www.edu.gov.on.ca/eng/document/curricul/ojibwe.pdf#page=23",
                  language: "Western Ojibwe", locator: "Ojibwe and Cree, PDF p. 23",
                  claim: "A secondary third person, as in Western Ojibwe Fredan with an obviative suffix."),
            .init("proximate", "The locally primary third person.",
                  source: "https://www.edu.gov.on.ca/eng/document/curricul/ojibwe.pdf#page=23",
                  language: "Western Ojibwe", locator: "Ojibwe and Cree, PDF p. 23",
                  claim: "The locally primary third person, as with John in the Western Ojibwe example."),
        ])
    }

    static var person: Self {
        .init("person", "Grammatical relation to the speech participants.", values: [
            .init("first", "Includes the speaker.",
                  source: ud("Person"), language: "Czech",
                  locator: "Person, 1"),
            .init("second", "Addresses the listener or listeners.",
                  source: ud("Person"), language: "Czech",
                  locator: "Person, 2"),
            .init("third", "Typically refers to participants other than the speaker and addressee.",
                  source: ud("Person"), language: "Czech",
                  locator: "Person, 3"),
        ])
    }

    static var polarity: Self {
        .init("polarity", "Grammatical marking of affirmation or negation.", values: [
            .init("negative", "Marks grammatical negation.",
                  source: ud("Polarity"), language: "Czech",
                  locator: "Polarity, Neg"),
            .init("positive", "The affirmative member of a grammatical contrast.",
                  source: ud("Polarity"), language: "Czech",
                  locator: "Polarity, Pos"),
        ])
    }

    static var realityStatus: Self {
        .init("reality-status", "Grammatical marking of whether a situation is presented as realized, according to the local distribution.", values: [
            .init("irrealis", "Presents a situation as unrealized in the local distribution.",
                  source: "https://www.cabeceras.org/ldm_publications/Nanti_reality_status_LiTy_v5.pdf#page=14",
                  language: "Nanti", locator: "Michael, Nanti, table 2",
                  claim: "Marks the situation as unrealized. Nanti uses a prefix and suffix with locally conditioned forms."),
            .init("realis", "Marks the situation as realized under the local distribution.",
                  source: "https://www.cabeceras.org/ldm_publications/Nanti_reality_status_LiTy_v5.pdf#page=14",
                  language: "Nanti", locator: "Michael, Nanti, table 2",
                  claim: "Marks the situation as realized under the local distribution, as in Nanti realis inflection."),
        ])
    }

    static var relativeTime: Self {
        .init("relative-time", "The temporal relation between specified events in a clause linkage construction.", values: [
            .init("sequential", "A medial verb marks its event as preceding the next event in a clause chain.",
                  source: "https://kups.ub.uni-koeln.de/9757/1/Suter-HuonCompMorph.pdf#page=157",
                  language: "Huon Tip systems", locator: "Suter, p. 157 of PDF",
                  claim: "A medial verb marks its event as preceding the next event in a clause chain, as in Huon Tip systems."),
            .init("simultaneous", "Marks temporal overlap between the linked events.",
                  source: "https://www.degruyterbrill.com/document/doi/10.1515/9780824842581-011/pdf?licenseType=open-access#page=18",
                  language: "Enga", locator: "Papuan Languages, p. 183",
                  claim: "Marks temporal overlap between the linked events. Enga -o also marks same subject."),
        ])
    }

    static var specificity: Self {
        .init("specificity", "Whether a form singles out a particular referent.", values: [
            .init("nonspecific", "No particular referent is intended.",
                  source: wals(38), language: "Futuna-Aniwa", locator: "Dryer, WALS 38, ex. 9",
                  claim: "No particular referent is intended, as with Futuna-Aniwa sa for any fish in a negative clause."),
            .init("specific", "The speaker has a particular referent in mind.",
                  source: wals(38), language: "Futuna-Aniwa", locator: "Dryer, WALS 38, ex. 9",
                  claim: "The speaker has a particular referent in mind. Futuna-Aniwa ta can occur for a particular rock introduced indefinitely."),
        ])
    }

    static var switchReference: Self {
        .init("switch-reference", "Marking of reference continuity across linked clauses, as defined in the local analysis.", values: [
            .init("different-subject", "Marks disjoint subject reference in that system.",
                  source: "https://era.ed.ac.uk/server/api/core/bitstreams/39fc994c-8faf-4a41-aeee-4ecdc52e4723/content#page=10",
                  language: "Mojave", locator: "Stirling, example 1b",
                  claim: "Marks disjoint subject reference in that system, as in Mojave -m."),
            .init("same-subject", "Marks continuity of subject reference in a canonical system.",
                  source: "https://era.ed.ac.uk/server/api/core/bitstreams/39fc994c-8faf-4a41-aeee-4ecdc52e4723/content#page=10",
                  language: "Mojave", locator: "Stirling, example 1a",
                  claim: "Marks continuity of subject reference in a canonical system, as in Mojave -k."),
        ])
    }

    static var tense: Self {
        .init("tense", "Grammatical location in time relative to an anchor, often the moment of speech.", values: [
            .init("future", "Typically follows the temporal anchor.",
                  source: ud("Tense"), language: "Spanish",
                  locator: "Tense, Fut"),
            .init("nonfuture", "Groups present and past uses against future in systems such as Dyirbal.",
                  source: "https://www.cs.brandeis.edu/~cs112/cs112-2004/newReadings/TenseAspect.pdf#page=9",
                  language: "Dyirbal", locator: "Tense and Aspect, p. 9"),
            .init("nonpast", "Groups present and future uses against past.",
                  source: "https://arts-sciences.buffalo.edu/content/dam/arts-sciences/linguistics/AlumniDissertations/Nishiyama%20dissertation.pdf#page=30",
                  language: "Japanese", locator: "Nishiyama, p. 30 of PDF",
                  claim: "Groups present and future uses against past, as in Japanese verbal -(r)u."),
            .init("past", "Typically precedes the temporal anchor.",
                  source: ud("Tense"), language: "English",
                  locator: "Tense, Past"),
            .init("pluperfect", "A form locating an event before a past reference point.",
                  source: ud("Tense"), language: "Portuguese", locator: "UD Tense, Pqp",
                  claim: "A form locating an event before a past reference point, as in Portuguese estivera."),
            .init("present", "Typically overlaps the temporal anchor.",
                  source: ud("Tense"), language: "English",
                  locator: "Tense, Pres"),
            .init("recent-past", "A closer past interval in a remoteness contrast. Its boundaries are locally defined.",
                  source: wals(66), language: "Yagua", locator: "WALS 66, table 1",
                  claim: "A closer past interval in a remoteness contrast. Yagua -jásiy covers a few hours earlier."),
            .init("remote-past", "A distant past interval. Its boundaries are locally defined.",
                  source: wals(66), language: "Yagua", locator: "WALS 66, table 1",
                  claim: "A distant past interval. Yagua -jada includes a legendary past use."),
        ])
    }

    static var transitivity: Self {
        .init("transitivity", "The grammatical argument pattern of a selected predicate use.", values: [
            .init("intransitive", "A use without a direct object in its argument pattern.",
                  source: "https://apics-online.info/surveys/22", language: "Tok Pisin", locator: "APiCS 22 §6.2, example 16",
                  claim: "A use without a direct object in its argument pattern, as in Tok Pisin kuk."),
            .init("transitive", "A use licensing a direct object in the grammatical argument pattern.",
                  source: "https://apics-online.info/surveys/22",
                  language: "Tok Pisin", locator: "APiCS 22 §6.2, examples 15–17",
                  claim: "A use licensing a direct object, as in Tok Pisin kuk-im. Other transitive verbs such as gat lack this suffix."),
        ])
    }

    static func ud(_ feature: String) -> String {
        "https://universaldependencies.org/u/feat/\(feature).html"
    }

    static var valencyChange: Self {
        .init("valency-change", "Grammatical changes to the argument pattern relative to a base predicate.", values: [
            .init("applicative", "Introduces an object relative to the base argument pattern.",
                  source: wals(109), language: "Tukang Besi", locator: "WALS 109, example 1",
                  claim: "Introduces an object relative to the base pattern. Tukang Besi -ako introduces a beneficiary in the cited use."),
            .init("causative", "Adds a causing participant and relates the causing and caused events. Japanese ik-ase-ta illustrates a morphological causative.",
                  source: wals(111), language: "Japanese", locator: "WALS 111, example 1"),
        ])
    }

    static var verbForm: Self {
        .init("verb-form", "The grammatical form of a verb in a construction.", values: [
            .init("converb", "A dependent verbal form typically used adverbially.",
                  source: ud("VerbForm"), language: "Czech",
                  locator: "VerbForm, Conv"),
            .init("finite", "A form that can serve as the main verb of a clause and typically carries tense, mood or agreement.",
                  source: ud("VerbForm"), language: "English",
                  locator: "VerbForm, Fin"),
            .init("gerundive", "Verbal adjective used, for example, in the Latin obligation construction with laudandus.",
                  source: ud("VerbForm"), language: "Latin", locator: "UD VerbForm, Gdv"),
            .init("infinitive", "A nonfinite form often used as a complement.",
                  source: ud("VerbForm"), language: "German",
                  locator: "VerbForm, Inf"),
            .init("participle", "A verbal form used in constructions such as modifiers and compound tenses.",
                  source: ud("VerbForm"), language: "English",
                  locator: "VerbForm, Part"),
            .init("supine", "A specialized nonfinite form whose distribution is defined locally.",
                  source: ud("VerbForm"), language: "Swedish and Slavic languages", locator: "UD VerbForm, Sup",
                  claim: "A specialized nonfinite form. Swedish ätit follows ha in the perfect. Retain the distinct local distribution of Slavic supines."),
            .init("verbal-noun", "A verbal form with nominal distribution. A derived noun can be a separate lexeme.",
                  source: ud("VerbForm"), language: "Czech", locator: "UD VerbForm, Vnoun",
                  claim: "A form with nominal distribution, as in Czech dělání. A derived noun can have a separate lexeme."),
        ])
    }

    static var voice: Self {
        .init("voice", "How a predicate's participants are expressed as grammatical arguments.", values: [
            .init("active", "Gives the baseline pattern of grammatical arguments.",
                  source: ud("Voice"), language: "Czech",
                  locator: "Voice, Act"),
            .init("antipassive", "Demotes or suppresses the transitive patient-like object.",
                  source: wals(108), language: "Chukchi", locator: "WALS 108, example 1",
                  claim: "Demotes or suppresses the transitive patient-like object, as in the Chukchi carrying example."),
            .init("middle", "Marks a construction with a centrally involved or affected subject, as defined locally.",
                  source: ud("Voice"), language: "Ancient Greek",
                  locator: "Voice, Mid"),
            .init("passive", "Demotes or suppresses the corresponding active subject.",
                  source: ud("Voice"), language: "Czech",
                  locator: "Voice, Pass"),
            .init("reciprocal", "Verbal marking gives participants mutual roles.",
                  source: wals(106), language: "Kolyma Yukaghir", locator: "WALS 106, example 2",
                  claim: "Verbal marking gives participants mutual roles, as with Kolyma Yukaghir n’e-."),
            .init("reflexive", "Verbal marking associates the initiating and affected roles with the same participant. One reading of Imbabura Quechua -ri.",
                  source: wals(106), language: "Imbabura Quechua", locator: "WALS 106, example 3a"),
        ])
    }

}

private extension BuiltInCatalogData {
    static func wals(_ chapter: Int) -> String {
        "https://wals.info/chapter/\(chapter)"
    }
}
