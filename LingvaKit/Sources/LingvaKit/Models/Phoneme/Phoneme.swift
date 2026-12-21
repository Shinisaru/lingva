public struct Phone: IPAUnit {
    public let id: String
    public let symbol: String

    public init(_ symbol: String) {
        self.id = "[\(symbol)]"
        self.symbol = symbol
    }
}

public class Phoneme: Equatable {
//    public enum Glottalization: String, LngUnit {
//        case ejective, none, stop
//    }
//
//    public enum Length: String, LngUnit {
//        case long, overlong, short
//    }
//
//    public enum Phonation: String, LngUnit {
//        case breathy, creaky, modal, voiceless
//    }

    public init(id: String) {
        self.id = id
    }

    public static func == (lhs: Phoneme, rhs: Phoneme) -> Bool {
        lhs.id == rhs.id
    }

//    public let glottalization: Glottalization
    public let id: String
//    public let length: Length
//    public let phonation: Phonation
//    public let symbol: String // IPA symbol
//
//    public internal(set) var allaphones: [Phone] = []
//
//    // internal by design
//    init(glottalization: Glottalization, length: Length, phonation: Phonation, symbol: String) {
//        self.glottalization = glottalization
//        self.id = "/\(symbol)/"
//        self.length = length
//        self.phonation = phonation
//        self.symbol = symbol
//    }
//
//    @discardableResult
//    public func allaphone(_ phone: Phone) -> Self {
//        allaphones.append(phone)
//        return self
//    }
}

//public final class Consonant: Phoneme {
//    public enum Manner: String, Codable, Hashable {
//        case affricate, approximant, fricative, nasal, nasalized, plosive, trill
//    }
//
//    public enum Placing: String, Codable, Hashable {
//        case alveolar, bilabial, dental, glottal, labiodental, palatal, postalveolar, uvular, velar
//    }
//
//    public let manner: Manner
//    public let placing: Placing
//
//    public init(
//        _ symbol: String,
//        manner: Manner,
//        placing: Placing,
//        glottalization: Glottalization = .none,
//        length: Length = .short,
//        phonation: Phonation = .modal
//    ) {
//        self.manner = manner
//        self.placing = placing
//        self.symbol = symbol
//        self.voiced = voiced
//    }
//}
//
//public struct Vowel: Phoneme {
//    public enum Backness: String, Codable, Hashable {
//        case back, central, front
//    }
//
//    public enum Height: String, Codable, Hashable {
//        case high, low, mid
//    }
//
//
//}
