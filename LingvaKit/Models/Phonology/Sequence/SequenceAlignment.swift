/// Bidirectional correspondence between original and surface occurrences, flattened in word order.
public struct SequenceAlignment: Equatable {
    public let applications: [SequenceApplication]
    /// An empty row records deletion of this input.
    public let inputOutputs: [[Int]]
    /// An empty row records an inserted output.
    public let outputSources: [[Int]]
    /// The original syllable index, or nil for a newly created syllable.
    public let syllableSources: [Int?]

    /// The one-to-one correspondence for a word without a sequence rewrite.
    public init(syllables: [SyllableRealization]) {
        let count = syllables.reduce(0) { $0 + $1.onset.count + $1.nucleus.count + $1.coda.count }
        let identity = (0..<count).map { [$0] }
        applications = []
        inputOutputs = identity
        outputSources = identity
        syllableSources = syllables.indices.map(Optional.some)
    }

    init(derivation: SequenceDerivation, inputCount: Int) {
        applications = derivation.applications
        outputSources = derivation.outputs.map(\.sources)
        inputOutputs = outputSources.enumerated().reduce(into: Array(repeating: [], count: inputCount)) { links, output in
            output.element.forEach { links[$0].append(output.offset) }
        }
        syllableSources = derivation.syllableSources
    }
}

extension SequenceDerivation {
    func realizedSyllables(using inputs: [PhoneRealization]) -> [SyllableRealization] {
        let phones = outputs.reduce(into: Array(repeating: [Syllable.Constituent: [PhoneRealization]](), count: syllableSources.count)) { result, output in
            let phone: PhoneRealization = switch output.material {
            case let .input(index): inputs[index]
            case let .phone(value): .realized(value)
            }
            result[output.syllableIndex][output.constituent, default: []].append(phone)
        }
        return phones.map { SyllableRealization(coda: $0[.coda] ?? [], nucleus: $0[.nucleus] ?? [], onset: $0[.onset] ?? []) }
    }
}
