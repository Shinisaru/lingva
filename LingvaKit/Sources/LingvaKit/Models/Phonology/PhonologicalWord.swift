import Foundation

/// The ordered syllables supplied to Phonology as one complete phonological word.
public typealias PhonologicalWord = [Syllable]

public struct EmptyPhonologicalWordError: LocalizedError, Equatable {
    public init() {}

    public var errorDescription: String? {
        "a phonological word must contain at least one syllable"
    }
}
