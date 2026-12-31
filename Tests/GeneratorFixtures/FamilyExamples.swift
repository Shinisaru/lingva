import Foundation
import LingvaGenerator

public enum FamilyExamples {
    public static let vectors: [(seed: UInt64, breadth: Int, variants: [UInt64], results: [String])] = [
        (0, 0, [0, 0, 0], ["FFI", "FFF", "FFI"]),
        (1, 0, [0, 0, 0], ["IIFF", "FII", "FFF"]),
        (42, 0, [0, 0, 0], ["FIFI", "FFF", "IFF"]),
        (42, 50, [0, 0, 0], ["FIFIFF", "FFF", "IFFF"]),
        (42, 100, [0, 0, 0], ["FIFIFFF", "FFF", "IFFFFF"]),
        (42, 0, [0, 1, 0], ["FIFI", "FFI", "IFF"]),
        (42, 0, [1, 1, 1], ["FFIF", "FFI", "FFI"]),
        (11, 0, [0], ["IFF"]),
        (11, 0, [1], ["IFF"])
    ]

    public static func sources(breadth: Int = 0) throws -> [SourceSpec] {
        try ["Humans", "Elves", nil].map { try SourceSpec(name: $0, counts: .automatic(breadth: breadth)) }
    }
}
