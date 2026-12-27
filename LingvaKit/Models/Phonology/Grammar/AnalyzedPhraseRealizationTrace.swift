/// An analyzed reading, its phonological realization, and evidence for the grammatical phone choices.
public struct AnalyzedPhraseRealizationTrace: Equatable {
    public struct Address: Equatable, Sendable {
        /// Zero-based index after flattening the syllables in this word.
        public let segmentIndex: Int
        public let wordIndex: Int

        public init(wordIndex: Int, segmentIndex: Int) {
            self.segmentIndex = segmentIndex
            self.wordIndex = wordIndex
        }
    }

    public struct Application: Equatable, Sendable {
        public let ruleID: String
        public let targetInput: Address
        /// All surface copies of the input that carry this choice before phrase rules.
        public let targetOutputs: [Address]
        /// Indices address morpheme occurrences in the supplied analysis.
        public let targetOccurrence: Int
        public let triggerInput: Address
        public let triggerOccurrence: Int

        public init(ruleID: String, targetInput: Address, targetOutputs: [Address], targetOccurrence: Int,
                    triggerInput: Address, triggerOccurrence: Int) {
            self.ruleID = ruleID
            self.targetInput = targetInput
            self.targetOutputs = targetOutputs
            self.targetOccurrence = targetOccurrence
            self.triggerInput = triggerInput
            self.triggerOccurrence = triggerOccurrence
        }
    }

    public let analysis: AnalyzedPhonologicalPhrase
    public let applications: [Application]
    public let phraseTrace: PhraseRealizationTrace

    public init(analysis: AnalyzedPhonologicalPhrase, applications: [Application], phraseTrace: PhraseRealizationTrace) {
        self.analysis = analysis
        self.applications = applications
        self.phraseTrace = phraseTrace
    }
}
