import Foundation

/// Stress and lexical tone projected onto the explicitly hosted output of sequence rules.
public struct AlignedProsody: Equatable {
    /// One output mora. A nil source marks a newly created bearer.
    public struct MoraLink: Equatable {
        public let address: MoraAddress
        public let outputIndex: Int
        public let source: MoraAddress?

        public init(address: MoraAddress, outputIndex: Int, source: MoraAddress?) {
            self.address = address
            self.outputIndex = outputIndex
            self.source = source
        }
    }

    /// Annotated stress on a source syllable with no surviving syllable host.
    public let displacedStress: [Int: Syllable.Stress]
    /// Lexical tones with one unambiguous output mora and no overlapping syllable tone.
    public let moraTones: [MoraAddress: PhonologicalForm.Tone]
    /// Output moras in word order. Each link also identifies its supporting output segment.
    public let moras: [MoraLink]
    public let stresses: [Syllable.Stress]
    public let syllableTones: [Int: PhonologicalForm.Tone]
    /// Original annotations with zero or several output bearers, or an overlapping surface syllable tone.
    public let unresolvedMoraTones: [MoraAddress: PhonologicalForm.Tone]
    public let unresolvedSyllableTones: [Int: PhonologicalForm.Tone]

    public init(
        displacedStress: [Int: Syllable.Stress], moraTones: [MoraAddress: PhonologicalForm.Tone], moras: [MoraLink],
        stresses: [Syllable.Stress], syllableTones: [Int: PhonologicalForm.Tone],
        unresolvedMoraTones: [MoraAddress: PhonologicalForm.Tone], unresolvedSyllableTones: [Int: PhonologicalForm.Tone]
    ) {
        self.displacedStress = displacedStress
        self.moraTones = moraTones
        self.moras = moras
        self.stresses = stresses
        self.syllableTones = syllableTones
        self.unresolvedMoraTones = unresolvedMoraTones
        self.unresolvedSyllableTones = unresolvedSyllableTones
    }
}

/// A rule requests a mora that the matched input segment does not carry.
public struct SequenceMoraReferenceError: Equatable, LocalizedError {
    public let inputIndex: Int
    public let moraIndex: Int
    public let outputIndex: Int

    public init(inputIndex: Int, moraIndex: Int, outputIndex: Int) {
        self.inputIndex = inputIndex
        self.moraIndex = moraIndex
        self.outputIndex = outputIndex
    }

    public var errorDescription: String? {
        "output segment \(outputIndex) refers to missing mora \(moraIndex) on input segment \(inputIndex)"
    }
}

extension Phonology {
    /// Lexical annotations have already been validated against this variety by the form entry point.
    func sequenceProsody(
        for word: PhonologicalWord, syllableTones sourceSyllableTones: [Int: PhonologicalForm.Tone],
        moraTones sourceMoraTones: [MoraAddress: PhonologicalForm.Tone], derivation: SequenceDerivation
    ) throws -> AlignedProsody {
        let sources = derivation.syllableSources
        let surviving = Set(sources.compactMap { $0 })
        let stresses = sources.map { $0.map { word[$0].stress } ?? .unannotated }
        let displacedStress = word.enumerated().reduce(into: [Int: Syllable.Stress]()) { result, item in
            if !surviving.contains(item.offset) && item.element.stress != .unannotated {
                result[item.offset] = item.element.stress
            }
        }
        let syllableTones = sources.enumerated().reduce(into: [Int: PhonologicalForm.Tone]()) { result, item in
            result[item.offset] = item.element.flatMap { sourceSyllableTones[$0] }
        }
        let links = try moraLinks(in: derivation, word: word)
        let destinations = Dictionary(grouping: links, by: \.source)
        var moraTones: [MoraAddress: PhonologicalForm.Tone] = [:]
        var unresolved: [MoraAddress: PhonologicalForm.Tone] = [:]
        sourceMoraTones.forEach { source, tone in
            let candidates = destinations[source] ?? []
            if candidates.count == 1, let address = candidates.first?.address, syllableTones[address.syllableIndex] == nil {
                moraTones[address] = tone
            } else {
                unresolved[source] = tone
            }
        }
        return AlignedProsody(
            displacedStress: displacedStress, moraTones: moraTones, moras: links, stresses: stresses, syllableTones: syllableTones,
            unresolvedMoraTones: unresolved, unresolvedSyllableTones: sourceSyllableTones.filter { !surviving.contains($0.key) }
        )
    }
}

private extension Phonology {
    func moraLinks(in derivation: SequenceDerivation, word: PhonologicalWord) throws -> [AlignedProsody.MoraLink] {
        let inputMoras = try sourceMoras(in: word, for: derivation)
        var moraCounts = Array(repeating: 0, count: derivation.syllableSources.count)
        return try derivation.outputs.enumerated().flatMap { outputIndex, output -> [AlignedProsody.MoraLink] in
            let origins: [MoraAddress?]
            switch output.moraPlan {
            case let .inherit(offset):
                origins = (inputMoras[output.matchStart + offset] ?? []).map(Optional.some)
            case let .specified(items):
                origins = try items.map { item in
                    switch item {
                    case .new: return nil
                    case let .input(segment, mora):
                        let inputIndex = output.matchStart + segment
                        let bearers = inputMoras[inputIndex] ?? []
                        if !bearers.indices.contains(mora) {
                            throw SequenceMoraReferenceError(inputIndex: inputIndex, moraIndex: mora, outputIndex: outputIndex)
                        }
                        return bearers[mora]
                    }
                }
            }
            return origins.map { source in
                let index = output.syllableIndex
                let address = MoraAddress(syllableIndex: index, moraIndex: moraCounts[index])
                moraCounts[index] += 1
                return AlignedProsody.MoraLink(address: address, outputIndex: outputIndex, source: source)
            }
        }
    }

    /// Compute source addresses up to the last requested bearer in each syllable. Later segments cannot
    /// affect those addresses, and a partial analysis may legitimately omit the counts for deleted material.
    func sourceMoras(in word: PhonologicalWord, for derivation: SequenceDerivation) throws -> [Int: [MoraAddress]] {
        guard let analysis = moraicAnalysis else { return [:] }
        let requested = derivation.outputs.reduce(into: Set<Int>()) { indices, output in
            switch output.moraPlan {
            case let .inherit(offset): indices.insert(output.matchStart + offset)
            case let .specified(origins):
                origins.forEach { origin in
                    switch origin {
                    case let .input(segment, _): indices.insert(output.matchStart + segment)
                    case .new: break
                    }
                }
            }
        }

        var start = 0
        return try word.enumerated().reduce(into: [:]) { result, item in
            let syllable = item.element
            let nucleusStart = start + syllable.onset.count
            let codaStart = nucleusStart + syllable.nucleus.count
            start = codaStart + syllable.coda.count
            let codaEnd = syllable.coda.indices.last { requested.contains(codaStart + $0) && analysis.moraicCodas.contains(syllable.coda[$0]) }
            let nucleusEnd = codaEnd == nil ? syllable.nucleus.indices.last { requested.contains(nucleusStart + $0) } : syllable.nucleus.indices.last
            guard let nucleusEnd else { return }
            let prefix = try Syllable(coda: codaEnd.map { Array(syllable.coda[...$0]) } ?? [],
                                      nucleus: Array(syllable.nucleus[...nucleusEnd]), stress: syllable.stress)
            try moras(in: prefix, at: item.offset).forEach { mora in
                let base = mora.constituent == .coda ? codaStart : nucleusStart
                if requested.contains(base + mora.position) {
                    result[base + mora.position, default: []].append(mora.address)
                }
            }
        }
    }
}
