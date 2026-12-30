public struct Vowel: Codable, Equatable, Sendable {
    public enum Backness: String, Codable, Sendable {
        case front, nearFront, central, nearBack, back
    }

    public enum Height: String, Codable, Sendable {
        case close, nearClose, closeMid, mid, openMid, nearOpen, open
    }

    public enum LipRounding: String, Codable, Sendable {
        case unrounded, rounded
    }

    public enum Test: Codable, Hashable, Sendable {
        public enum QualityPosition: String, Codable, Hashable, Sendable {
            case final, initial
        }
        case backness(Backness, at: QualityPosition)
        case height(Height, at: QualityPosition)
        case rounding(LipRounding, at: QualityPosition)
        case tongueRoot(TongueRootPosition, at: QualityPosition)
    }

    public enum TongueRootPosition: String, Codable, Sendable {
        case unmarked, advanced, retracted
    }

    public struct Quality: Codable, Equatable, Sendable {
        public let backness: Backness
        public let height: Height
        public let rounding: LipRounding
        public let tongueRoot: TongueRootPosition

        public init(height: Height, backness: Backness, rounding: LipRounding, tongueRoot: TongueRootPosition) {
            self.height = height
            self.backness = backness
            self.rounding = rounding
            self.tongueRoot = tongueRoot
        }
    }

    public let initialQuality: Quality
    /// Additional targets in their order of articulation within this vowel.
    public let subsequentQualities: [Quality]

    public init(initialQuality: Quality, subsequentQualities: [Quality] = []) {
        self.initialQuality = initialQuality
        self.subsequentQualities = subsequentQualities
    }

    private enum CodingKeys: String, CodingKey {
        case initialQuality, subsequentQualities
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        initialQuality = try fields.decode(Quality.self, forKey: .initialQuality)
        subsequentQualities = try fields.decode([Quality].self, forKey: .subsequentQualities)
    }
}

public extension Vowel.Quality {
    private enum CodingKeys: String, CodingKey {
        case height, backness, rounding, tongueRoot
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        height = try fields.decode(Vowel.Height.self, forKey: .height)
        backness = try fields.decode(Vowel.Backness.self, forKey: .backness)
        rounding = try fields.decode(Vowel.LipRounding.self, forKey: .rounding)
        tongueRoot = try fields.decode(Vowel.TongueRootPosition.self, forKey: .tongueRoot)
    }
}



