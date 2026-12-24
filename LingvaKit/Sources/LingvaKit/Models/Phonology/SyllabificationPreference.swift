/// A variety's choice among syllabifications licensed by its constituent patterns.
public enum SyllabificationPreference: String, Codable {
    /// Prefer the longest legal medial onset for each pair of adjacent, fixed nuclei.
    case maximalOnset
    /// Retain every licensed analysis.
    case unranked
}

public extension Phonology {
    /// Returns the licensed analyses favored by this variety. Distinct choices of
    /// nucleus occurrences remain available under either preference.
    func preferredSyllabifications(of ids: [Phoneme.ID]) throws -> AnySequence<PhonologicalWord> {
        try syllabifications(of: ids, preference: syllabificationPreference)
    }
}
