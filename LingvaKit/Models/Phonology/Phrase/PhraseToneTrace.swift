/// The original associations, their surface projection, and the final tone targets.
public struct PhraseToneTrace: Equatable, Sendable {
    public struct Association: Equatable, Sendable {
        public let bearer: PhraseToneAnalysis.Bearer
        /// An empty array records explicit tonelessness. Several targets on a realized bearer form an ordered contour.
        public let targets: [Target]

        public init(bearer: PhraseToneAnalysis.Bearer, targets: [Target]) {
            self.bearer = bearer
            self.targets = targets
        }
    }

    public struct Target: Equatable, Sendable {
        /// Empty for tones inherited from a form's categorical tone annotations.
        public let occurrenceIDs: [PhraseToneAnalysis.Occurrence.ID]
        public let toneID: String

        public init(toneID: String, occurrenceIDs: [PhraseToneAnalysis.Occurrence.ID]) {
            self.occurrenceIDs = occurrenceIDs
            self.toneID = toneID
        }
    }

    public let analysis: PhraseToneAnalysis
    /// Appended targets with an unannotated lexical prefix.
    public let incompleteBearers: [PhraseToneAnalysis.Bearer]
    /// Surface associations before docking or sandhi. Original links, including displaced links, are in `analysis`.
    public let projected: [Association]
    public let realized: [Association]
    /// Alternatives for a categorical tone or an appended single target, including their origins.
    public let undetermined: [Association]

    public init(
        analysis: PhraseToneAnalysis, projected: [Association], realized: [Association],
        undetermined: [Association] = [], incompleteBearers: [PhraseToneAnalysis.Bearer] = []
    ) {
        self.analysis = analysis
        self.incompleteBearers = incompleteBearers
        self.projected = projected
        self.realized = realized
        self.undetermined = undetermined
    }
}

extension PhraseToneTrace {
    static func realize(
        _ analysis: PhraseToneAnalysis, in phrase: PhonologicalPhrase, forms: [PhonologicalForm],
        traces: [WordRealizationTrace], rules: [PhrasePhonology.ToneRule], openRight: Bool
    ) -> (trace: PhraseToneTrace, tones: [[PhraseProsody.Tone]]) {
        let projected = projection(of: analysis, through: traces)
        let docking = dock(analysis, on: projected, through: traces)
        var result = docking.tier
        let lexicalMoraHosts = forms.map { Set($0.moraTones.keys.map(\.syllableIndex)) }
        let sourceMoraHosts = Set((analysis.occurrences.flatMap(\.bearers) + analysis.tonelessBearers).compactMap { bearer -> Bearer? in
            switch bearer {
            case let .mora(word, syllable, _): .syllable(word: word, syllable: syllable)
            case .syllable: nil
            }
        })
        var derivation = PhraseToneDerivation(rules: rules)
        let categories = traces.enumerated().map { word, trace in
            trace.alignment.syllableSources.enumerated().map { index, source in
                let bearer = Bearer.syllable(word: word, syllable: index)
                if let targets = result[bearer] {
                    guard targets.count == 1, let target = targets.first else { return derivation.ineligible }
                    if docking.incomplete.contains(bearer) {
                        return derivation.choice([derivation.ineligible, derivation.tone(target.toneID)])
                    }
                    return derivation.tone(target.toneID)
                }
                // A mora arriving from another input syllable could be displaced by a missing syllable tone.
                guard let source,
                      !lexicalMoraHosts[word].contains(source),
                      !sourceMoraHosts.contains(.syllable(word: word, syllable: source)) else { return derivation.ineligible }
                return derivation.missingTone()
            }
        }
        let surface: [[Int]]
        if analysis.sandhiCycles.isEmpty {
            let outside = openRight ? derivation.missingTone() : nil
            surface = applying(to: categories, in: phrase, cycle: nil, outside: outside, with: &derivation)
        } else {
            let tiers = Dictionary(uniqueKeysWithValues: phrase.phrasing.map { ($0.id, $0.breaks) })
            surface = analysis.sandhiCycles.reduce(categories) { input, cycle in
                applying(to: input, in: phrase, cycle: tiers[cycle], outside: nil, with: &derivation)
            }
        }

        var undetermined: [Bearer: [Target]] = [:]
        let tones = surface.enumerated().map { word, syllables in
            syllables.enumerated().map { index, reference -> PhraseProsody.Tone in
                let bearer = Bearer.syllable(word: word, syllable: index)
                // A compatibility choice is evidence for sandhi, not an annotation of the missing input.
                guard let targets = result[bearer] else { return .unannotated }
                if targets.isEmpty { return .toneless }
                let incomplete = docking.incomplete.contains(bearer)
                guard targets.count == 1, let target = targets.first else { return incomplete ? .undetermined : .unannotated }
                let ids = Set(derivation.outcomes(of: reference).map { $0.toneID ?? target.toneID })
                if let id = ids.first, ids.count == 1 {
                    result[bearer] = [.init(toneID: id, occurrenceIDs: target.occurrenceIDs)]
                    return incomplete ? .undetermined : .specified(id)
                }
                result[bearer] = nil
                undetermined[bearer] = ids.sorted().map { .init(toneID: $0, occurrenceIDs: target.occurrenceIDs) }
                return .undetermined
            }
        }
        return (.init(analysis: analysis, projected: associations(in: projected), realized: associations(in: result),
                      undetermined: associations(in: undetermined),
                      incompleteBearers: docking.incomplete.sorted(by: ordered)), tones)
    }
}

private extension PhraseToneTrace {
    typealias Bearer = PhraseToneAnalysis.Bearer
    typealias Tier = [Bearer: [Target]]

    static func applying(
        to input: [[Int]], in phrase: PhonologicalPhrase, cycle: Set<Int>?, outside: Int?,
        with derivation: inout PhraseToneDerivation
    ) -> [[Int]] {
        if derivation.rules.isEmpty { return input }
        return input.enumerated().map { word, syllables in
            syllables.enumerated().map { syllable, target in
                let following: Int
                if syllable + 1 < syllables.count {
                    guard cycle != nil else { return target }
                    following = syllables[syllable + 1]
                } else if word + 1 < input.count {
                    guard phrase.boundaries[word] == .word, cycle?.contains(word + 1) != true,
                          let first = input[word + 1].first else { return target }
                    following = first
                } else {
                    guard let outside else { return target }
                    following = outside
                }
                return derivation.applying(to: target, before: following)
            }
        }
    }

    static func associations(in tier: Tier) -> [Association] {
        tier.map { Association(bearer: $0.key, targets: $0.value) }.sorted { ordered($0.bearer, $1.bearer) }
    }

    static func dock(
        _ analysis: PhraseToneAnalysis, on projected: Tier, through traces: [WordRealizationTrace]
    ) -> (tier: Tier, incomplete: Set<Bearer>) {
        if analysis.dockings.isEmpty { return (projected, []) }
        let occurrences = Dictionary(uniqueKeysWithValues: analysis.occurrences.map { ($0.id, $0) })
        let hosts = traces.map { trace in
            trace.alignment.syllableSources.enumerated().compactMap { offset, source in
                source.map { (source: $0, surface: offset) }
            }.max { ($0.source, $0.surface) < ($1.source, $1.surface) }?.surface
        }
        return analysis.dockings.reduce(into: (tier: projected, incomplete: Set<Bearer>())) { result, docking in
            guard let syllable = hosts[docking.word] else { return }
            let host = Bearer.syllable(word: docking.word, syllable: syllable)
            let targets = docking.occurrenceIDs.compactMap { id in
                occurrences[id].map { Target(toneID: $0.toneID, occurrenceIDs: [id]) }
            }
            if docking.mode != .replace && result.tier[host] == nil { result.incomplete.insert(host) }
            switch docking.mode {
            case .append:
                result.tier[host, default: []].append(contentsOf: targets)
            case .appendCoalescing:
                targets.forEach { target in
                    if let last = result.tier[host]?.last, last.toneID == target.toneID {
                        let merged = Target(toneID: target.toneID, occurrenceIDs: last.occurrenceIDs + target.occurrenceIDs)
                        result.tier[host]?.removeLast()
                        result.tier[host]?.append(merged)
                    } else {
                        result.tier[host, default: []].append(target)
                    }
                }
            case .replace:
                result.incomplete.remove(host)
                result.tier[host] = targets
            }
        }
    }

    static func ordered(_ left: Bearer, _ right: Bearer) -> Bool {
        let a = left.indices
        let b = right.indices
        return (a.word, a.syllable, a.mora ?? -1) < (b.word, b.syllable, b.mora ?? -1)
    }

    static func project(_ analysis: PhraseToneAnalysis, destinations: (Bearer) -> [Bearer]) -> Tier {
        var projected: Tier = [:]
        analysis.occurrences.forEach { occurrence in
            let target = Target(toneID: occurrence.toneID, occurrenceIDs: [occurrence.id])
            var seen: Set<Bearer> = []
            occurrence.bearers.forEach { source in
                destinations(source).forEach { output in
                    if seen.insert(output).inserted { projected[output, default: []].append(target) }
                }
            }
        }
        analysis.tonelessBearers.forEach { source in
            destinations(source).forEach { projected[$0] = [] }
        }
        return projected
    }

    static func projection(of analysis: PhraseToneAnalysis, through traces: [WordRealizationTrace]) -> Tier {
        var links: [Bearer: [Bearer]] = [:]
        var inherited: Tier = [:]
        traces.enumerated().forEach { word, trace in
            trace.alignment.syllableSources.enumerated().forEach { output, source in
                guard let source else { return }
                let bearer = Bearer.syllable(word: word, syllable: output)
                links[.syllable(word: word, syllable: source), default: []].append(bearer)
                inherited[bearer] = targets(for: trace.prosody?.syllableTones[output])
            }
            trace.prosody?.moras.forEach { link in
                let bearer = Bearer.mora(word: word, syllable: link.address.syllableIndex, mora: link.address.moraIndex)
                if let source = link.source {
                    links[.mora(word: word, syllable: source.syllableIndex, mora: source.moraIndex), default: []].append(bearer)
                }
                inherited[bearer] = targets(for: trace.prosody?.moraTones[link.address])
            }
        }
        let syllables = project(analysis) { source in
            source.indices.mora == nil ? links[source] ?? [] : []
        }
        let surface = inherited.merging(syllables) { _, authored in authored }
        let moras = project(analysis) { source in
            guard source.indices.mora != nil, let destinations = links[source],
                  destinations.count == 1, let destination = destinations.first else { return [] }
            let host = destination.indices
            guard surface[.syllable(word: host.word, syllable: host.syllable)] == nil else { return [] }
            return destinations
        }
        return surface.filter { bearer, _ in
            let host = bearer.indices
            return host.mora == nil || surface[.syllable(word: host.word, syllable: host.syllable)] == nil
        }.merging(moras) { _, authored in authored }
    }

    static func targets(for annotation: PhonologicalForm.Tone?) -> [Target]? {
        switch annotation {
        case let .specified(id): [.init(toneID: id, occurrenceIDs: [])]
        case .toneless: []
        case nil: nil
        }
    }
}

/// Expressions in an ordered decision diagram. Each input choice has one variable throughout the derivation.
private struct PhraseToneDerivation {
    enum Category: Hashable {
        case ineligible
        case tone(String)
    }

    private enum Node: Hashable {
        case branch(variable: Int, choices: [Int])
        case terminal(Category)
    }

    private struct RuleApplication: Hashable {
        let following: Int
        let target: Int
    }

    let rules: [String: [String: String]]

    private let inputCategories: [Int]
    private var applications: [RuleApplication: Int] = [:]
    private var nextVariable = 0
    private var nodes: [Node]
    private var references: [Node: Int]
    private var terminals: [Int: Set<Category>] = [:]

    init(rules: [PhrasePhonology.ToneRule]) {
        self.rules = Dictionary(grouping: rules, by: \.target).mapValues { candidates in
            Dictionary(uniqueKeysWithValues: candidates.map { ($0.following, $0.output) })
        }
        // A category outside all rule targets and triggers has the same effect as a toneless input here.
        let labels = Set(rules.flatMap { [$0.target, $0.following] }).sorted()
        let nodes = [.terminal(Category.ineligible)] + labels.map { Node.terminal(.tone($0)) }
        self.inputCategories = Array(nodes.indices)
        self.nodes = nodes
        self.references = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($0.element, $0.offset) })
    }

    mutating func applying(to target: Int, before following: Int) -> Int {
        let key = RuleApplication(following: following, target: target)
        if let result = applications[key] { return result }
        let result: Int
        switch (nodes[target], nodes[following]) {
        case (.terminal(.ineligible), _), (_, .terminal(.ineligible)):
            return target
        case let (.terminal(.tone(label)), _) where rules[label] == nil:
            return target
        case let (.terminal(.tone(label)), .terminal(.tone(trigger))):
            result = rules[label]?[trigger].map { tone($0) } ?? target
        case let (.branch(left, targets), .branch(right, donors)) where left == right:
            // Align branches for the same input bearer, even when both were changed in prior cycles.
            result = branching(on: left, choices: zip(targets, donors).map { applying(to: $0, before: $1) })
        case let (.branch(left, targets), .branch(right, _)) where left < right:
            result = branching(on: left, choices: targets.map { applying(to: $0, before: following) })
        case let (_, .branch(variable, donors)):
            result = branching(on: variable, choices: donors.map { applying(to: target, before: $0) })
        case let (.branch(variable, targets), .terminal):
            result = branching(on: variable, choices: targets.map { applying(to: $0, before: following) })
        }
        applications[key] = result
        return result
    }

    mutating func choice(_ options: [Int]) -> Int {
        defer { nextVariable += 1 }
        return branching(on: nextVariable, choices: options)
    }

    var ineligible: Int { 0 }

    mutating func missingTone() -> Int {
        choice(inputCategories)
    }

    mutating func outcomes(of node: Int) -> Set<Category> {
        if let cached = terminals[node] { return cached }
        let result: Set<Category>
        switch nodes[node] {
        case let .terminal(category):
            result = [category]
        case let .branch(_, choices):
            result = choices.reduce(into: []) { found, choice in
                found.formUnion(outcomes(of: choice))
            }
        }
        terminals[node] = result
        return result
    }

    mutating func tone(_ id: String) -> Int {
        intern(.terminal(.tone(id)))
    }

    private mutating func branching(on variable: Int, choices: [Int]) -> Int {
        let first = choices[0]
        if choices.dropFirst().allSatisfy({ $0 == first }) { return first }
        return intern(.branch(variable: variable, choices: choices))
    }

    private mutating func intern(_ node: Node) -> Int {
        if let reference = references[node] { return reference }
        let reference = nodes.count
        nodes.append(node)
        references[node] = reference
        return reference
    }
}

private extension PhraseToneDerivation.Category {
    var toneID: String? {
        switch self {
        case .ineligible: nil
        case let .tone(id): id
        }
    }
}
