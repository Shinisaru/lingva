/// A known form and the evidence recorded for it.
public struct WordForm: Equatable, Identifiable, Sendable {
    public struct Morpheme: Equatable, Identifiable, Sendable {
        /// Identity within this form. Several contributions can use the same local ID.
        public let id: String
        /// Identity in the variety's grammar.
        public let morphemeID: String

        public init(id: String, morphemeID: String) {
            self.id = id
            self.morphemeID = morphemeID
        }
    }

    /// Overt expression links address this form's local morpheme IDs.
    public let features: [String: PreparedGrammaticalReading.Feature]
    public let id: String
    /// Omission leaves membership unrecorded. A supplied list describes all overt morphemes.
    public let morphemes: [Morpheme]?
    /// Local morpheme IDs in contribution order. A discontinuous morpheme can recur.
    public let order: [String]?
    /// Phonological form IDs in order, when known. The same form may occur more than once.
    public let phonologicalFormIDs: [PhonologicalForm.ID]?

    public init(
        id: String, features: [String: PreparedGrammaticalReading.Feature] = [:], morphemes: [Morpheme]? = nil,
        order: [String]? = nil, phonologicalFormIDs: [PhonologicalForm.ID]? = nil
    ) {
        self.features = features
        self.id = id
        self.morphemes = morphemes
        self.order = order
        self.phonologicalFormIDs = phonologicalFormIDs
    }
}

extension WordForm {
    func validatePhonologicalFormReferences(in language: Language, path: [String]) throws {
        try phonologicalFormIDs?.enumerated().forEach { index, id in
            if id.isEmpty || language.phonologicalForms[id] == nil {
                throw Grammar.ValidationError(
                    path: path + ["phonologicalFormIDs", String(index)],
                    reason: id.isEmpty ? "empty phonological form ID" : "unknown phonological form `\(id)`"
                )
            }
        }
    }
}
