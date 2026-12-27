import LingvaKit

@main
struct WordPhonologyExample {
    static func main() throws {
        try contextualPhones()
        try syllabification()
        try nonlocalPhonotactics()
        try stressAndTone()
        try orderedFeatureChanges()
        try sequenceChanges()
    }
}

private extension WordPhonologyExample {
    static func consonant(
        _ id: String, place: Consonant.PlaceOfArticulation, manner: Consonant.MannerOfArticulation = .stop,
        phonation: Phoneme.Phonation = .voiceless, nasality: Phoneme.Nasality = .oral
    ) -> Phoneme {
        Phoneme(id: id, kind: .consonant(.init(manner: manner, primaryPlace: place, airstream: .pulmonicEgressive,
                                              aspiration: .unaspirated)),
                phonation: phonation, nasality: nasality, quantity: .short)
    }

    static func contextualPhones() throws {
        let members = inventory([consonant("p", place: .bilabial), consonant("t", place: .alveolar),
                                 consonant("s", place: .alveolar, manner: .fricative),
                                 consonant("n", place: .alveolar, phonation: .modal, nasality: .nasal),
                                 vowel("KIT", height: .nearClose)])
        let stops = PhonemeClass(id: "voiceless-stops", predicates: [.consonant(.manner(.stop)), .phonation(.voiceless)])
        let aspiration = ClassAllophonicRule(
            conditions: [.firstInOnset, .inStressedSyllable],
            output: .byMember(["p": Phone("pʰ"), "t": Phone("tʰ")])
        )
        let previous = AllophonicRule.Neighbour(direction: .previous, domain: .sameSyllable)
        let finalRelease = try AllophonicVariation(
            conditions: [.atWordEdge(.end), .inConstituent(.coda), .neighbour(previous, matches: .id("KIT"))],
            outputs: [Phone("p"), Phone("p̚")]
        )
        let phonology = try Phonology(
            classRules: [stops.id: [aspiration]], elsewherePhones: ["p": Phone("p"), "t": Phone("t")],
            phonemeClasses: [stops.id: stops], phonemeRules: fixedPhones(["s": "s", "n": "n", "KIT": "ɪ"]),
            phonemes: members, variationRules: ["p": [finalRelease]]
        )
        let pin = try Syllable(coda: ["n"], nucleus: ["KIT"], onset: ["p"], stress: .primary)
        let spin = try Syllable(coda: ["n"], nucleus: ["KIT"], onset: ["s", "p"], stress: .primary)
        let pip = try Syllable(coda: ["p"], nucleus: ["KIT"], onset: ["p"], stress: .primary)
        let fragment = try Syllable(nucleus: ["KIT"], onset: ["p"], stress: .unannotated)
        let released = try PhonologicalForm(
            id: "pip-released", syllables: [pip], phoneExceptions: [2: .init(phonemeID: "p", phone: Phone("p"))]
        )
        let language = try Language(id: "teaching-en", name: "English teaching profile", phonologicalForms: [released.id: released], phonology: phonology)
        let pinPhones = try phonology.realize(phonologicalWord: [pin])
        let spinPhones = try phonology.realize(phonologicalWord: [spin])
        let pipPhones = try phonology.realize(phonologicalWord: [pip])
        let releasedPhones = try language.realize(formID: released.id)
        let fragmentPhones = try phonology.realize(fragment)
        precondition(pinPhones[0].onset == [.realized(Phone("pʰ"))])
        precondition(spinPhones[0].onset == [.realized(Phone("s")), .realized(Phone("p"))])
        precondition(pipPhones[0].coda == [.variants([Phone("p"), Phone("p̚")])])
        precondition(releasedPhones[0].coda == [.realized(Phone("p"))])
        precondition(fragmentPhones.onset == [.undetermined])
        print("Contextual phones gave [pʰ] in pin, [p] in spin, and [p] or [p̚] at the end of pip.")
    }

    static func fixedPhones(_ transcriptions: [Phoneme.ID: String]) -> [Phoneme.ID: Set<AllophonicRule>] {
        transcriptions.mapValues { [.init(conditions: [], output: Phone($0))] }
    }

    static func inventory(_ members: [Phoneme]) -> [Phoneme.ID: Phoneme] {
        Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) })
    }

    static func nonlocalPhonotactics() throws {
        let members = inventory([vowel("a", height: .open), consonant("b", place: .bilabial, phonation: .modal),
                                 consonant("m", place: .bilabial, phonation: .modal, nasality: .nasal)])
        let wordBan = try NonlocalPhonotacticRule(
            id: "word-ban", domain: .word, left: .id("b"), right: .id("m"), order: .listed,
            minimumIntervening: 1, maximumIntervening: 1, effect: .forbidden
        )
        let rootPreference = try NonlocalPhonotacticRule(
            id: "root-cost", domain: .root, left: .id("b"), right: .id("m"), order: .either,
            minimumIntervening: 0, maximumIntervening: 0, effect: .penalty(2)
        )
        let phonology = try Phonology(phonemes: members, nonlocalRules: [wordBan, rootPreference])
        let ids = ["b", "a", "m"]
        let evaluation = try phonology.evaluatePhonotactics(of: ids, roots: [[0, 2]])
        let parses = try phonology.syllabifications(of: ids)
        precondition(evaluation.violations.map(\.interveningCount) == [1])
        precondition(evaluation.penalties.map(\.match.interveningCount) == [0] && evaluation.totalPenalty == 2)
        precondition(Array(parses).isEmpty)
        print("The same endpoints have word gap 1 and root gap 0. The word is forbidden and the root cost is 2.")
    }

    static func orderedFeatureChanges() throws {
        let members = inventory([vowel("a", height: .open), vowel("i", height: .close), consonant("t", place: .alveolar)])
        let donor = SegmentSearch(
            direction: .next, domain: .samePhonologicalWord, eligible: .feature(.isVowel),
            transparent: [.id("t")], blockers: []
        )
        let nasalize = AllophonicRule.FeatureChange(
            conditions: [.inStressedSyllable], stageID: "nasalize", operation: .set(.nasality(.nasal))
        )
        let copy = AllophonicRule.FeatureChange(
            conditions: [], stageID: "harmony", trigger: donor, operation: .copyFromTrigger(.nasality)
        )
        let phonology = try Phonology(
            phonemeRules: fixedPhones(["t": "t"]), phonemes: members,
            surfaceProfiles: ["a": SurfaceProfile(rules: [copy]), "i": SurfaceProfile(rules: [nasalize])],
            processStages: [.init(id: "nasalize", input: .underlying), .init(id: "harmony", input: .previousStage)]
        )
        let word = try [Syllable(nucleus: ["a"], stress: .unstressed),
                        Syllable(nucleus: ["i"], onset: ["t"], stress: .primary)]
        let trace = try phonology.trace(phonologicalWord: word)
        precondition(trace.syllables[0].nucleus == [.realized(Phone("ã"))])
        precondition(trace.guaranteedChanges.contains { $0.stageID == "harmony" && $0.targetIndex == 0 && $0.donorIndex == 2 })
        print("Harmony produced [ã] using the donor at underlying segment 2.")
    }

    static func sequenceChanges() throws {
        let members = inventory([vowel("a", height: .open), consonant("p", place: .bilabial),
                                 consonant("m", place: .bilabial, phonation: .modal, nasality: .nasal)])
        let finalMP = try SequenceRule(
            id: "final-mp", pattern: [.id("m"), .id("p")], atEnd: true,
            output: [.init(material: .input(0), placement: .input(0), moras: .inherit(0))]
        )
        let phonology = try Phonology(phonemeRules: fixedPhones(["a": "a", "m": "m", "p": "p"]),
                                      phonemes: members, sequenceRules: [finalMP])
        let word = try [Syllable(coda: ["m", "p"], nucleus: ["a"], stress: .unstressed)]
        let trace = try phonology.trace(phonologicalWord: word)
        precondition(trace.syllables[0].coda == [.realized(Phone("m"))])
        precondition(trace.alignment.inputOutputs == [[0], [1], []])
        precondition(trace.alignment.outputSources == [[0], [1]])
        precondition(trace.alignment.applications.map(\.ruleID) == ["final-mp"])
        print("Final /mp/ became [m]. Input segment 2 has no output.")
    }

    static func stressAndTone() throws {
        let members = inventory([vowel("a", height: .open), vowel("aa", height: .open, quantity: .long)])
        let phonology = try Phonology(
            phonemeRules: fixedPhones(["a": "a", "aa": "aː"]), phonemes: members, toneIDs: ["H", "L"],
            moraicAnalysis: .init(nucleusMoras: ["a": .one, "aa": .two], moraicCodas: []),
            primaryStressRule: .fixed(edge: .end, offset: 1), weightCriterion: .longVowel, alternatingSecondaryStress: true
        )
        let input = try ["a", "a", "a", "a", "aa", "a"].map { try Syllable(nucleus: [$0], stress: .unannotated) }
        let stress = try phonology.analyzingStress(in: input, lexicalStress: .replace)
        let weight = try phonology.weight(of: input[4])
        let moras = try phonology.moras(in: stress.word, at: 4)
        let form = try PhonologicalForm(id: "rhythm", syllables: stress.word, syllableTones: [0: .specified("L")], moraTones: [
            .init(syllableIndex: 4, moraIndex: 0): .specified("H"),
            .init(syllableIndex: 4, moraIndex: 1): .toneless
        ])
        let language = try Language(id: "teaching-prosody", name: "Teaching prosody", phonologicalForms: [form.id: form], phonology: phonology)
        let trace = try language.trace(formID: form.id)
        precondition(weight == .heavy && moras.count == 2)
        precondition(stress.word[4].stress == .primary && stress.feet.map(\.syllables) == [0..<2, 2..<4, 4..<6])
        precondition(trace.prosody?.moraTones == form.moraTones)
        print("Syllable 4 carries primary stress, a long vowel, and two moras.")
    }

    static func syllabification() throws {
        let members = inventory([vowel("a", height: .open), consonant("t", place: .alveolar), consonant("s", place: .alveolar, manner: .fricative)])
        let patterns: [Syllable.Constituent: Set<[Phoneme.Match]>] = [
            .onset: [[], [.id("t")], [.id("s"), .id("t")]], .nucleus: [[.id("a")]], .coda: [[], [.id("s")]]
        ]
        let phonology = try Phonology(phonemes: members, syllablePatterns: patterns, syllabificationPreference: .maximalOnset)
        let ids = ["a", "s", "t", "a"]
        let legal = try Array(phonology.syllabifications(of: ids))
        let preferred = try Array(phonology.preferredSyllabifications(of: ids))
        let contact = ForbiddenJuncture(kind: .codaOnset, left: .id("s"), right: .id("t"))
        let constrained = try Phonology(phonemes: members, syllablePatterns: patterns, forbiddenJunctures: [contact])
        let withoutForbiddenContact = try Array(constrained.syllabifications(of: ids))
        precondition(legal.count == 2 && preferred.count == 1 && preferred[0][1].onset == ["s", "t"])
        precondition(withoutForbiddenContact == preferred)
        try constrained.validate(phonologicalWord: preferred[0])
        print("/asta/ permits /as.ta/ and /a.sta/. Maximal onset selects /a.sta/, and the contact ban excludes /as.ta/.")
    }

    static func vowel(_ id: String, height: Vowel.Height, quantity: Phoneme.SegmentalQuantity = .short) -> Phoneme {
        let quality = Vowel.Quality(height: height, backness: .front, rounding: .unrounded, tongueRoot: .unmarked)
        return Phoneme(id: id, kind: .vowel(.init(initialQuality: quality)), phonation: .modal, nasality: .oral, quantity: quantity)
    }
}
