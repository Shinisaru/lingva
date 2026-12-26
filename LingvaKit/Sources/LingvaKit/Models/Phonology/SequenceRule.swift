/// A single replacement of a nonempty pattern over underlying segment occurrences.
/// All offsets in the output are zero-based relative to the beginning of the match.
public struct SequenceRule: Codable, Equatable, Identifiable, Sendable {
    public enum Material: Codable, Equatable, Sendable {
        case input(Int)
        case phone(Phone, sources: [Int])
    }

    public enum MoraOrigin: Codable, Equatable, Sendable {
        case input(segment: Int, mora: Int)
        case new
    }

    public enum Moras: Codable, Equatable, Sendable {
        case inherit(Int)
        case specified([MoraOrigin])
    }

    public struct Output: Codable, Equatable, Sendable {
        public let material: Material
        public let moras: Moras
        public let placement: Placement

        public init(material: Material, placement: Placement, moras: Moras) {
            self.material = material
            self.moras = moras
            self.placement = placement
        }
    }

    public enum Placement: Codable, Equatable, Sendable {
        case inSyllable(of: Int, constituent: Syllable.Constituent)
        case input(Int)
        case newSyllable(group: Int, constituent: Syllable.Constituent)
    }

    private enum CodingKeys: String, CodingKey {
        case atEnd, atStart, id, output, pattern
    }

    public let atEnd: Bool
    public let atStart: Bool
    public let id: String
    public let output: [Output]
    public let pattern: [Phoneme.Match]

    public init(id: String, pattern: [Phoneme.Match], atStart: Bool = false, atEnd: Bool = false, output: [Output]) throws {
        if pattern.isEmpty {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: ["pattern"], reason: "a sequence rule requires a nonempty input pattern")
        }
        try output.enumerated().forEach { index, item in
            try item.validate(offsets: pattern.indices, path: ["output", String(index)])
        }
        try Self.validateNewSyllables(in: output)
        self.atEnd = atEnd
        self.atStart = atStart
        self.id = id
        self.output = output
        self.pattern = pattern
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        do {
            try self.init(id: fields.decode(String.self, forKey: .id), pattern: fields.decode([Phoneme.Match].self, forKey: .pattern),
                          atStart: fields.decode(Bool.self, forKey: .atStart), atEnd: fields.decode(Bool.self, forKey: .atEnd),
                          output: fields.decode([Output].self, forKey: .output))
        } catch let LanguageConfigurationError.invalidField(_, path, reason) {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath + Self.codingPath(for: path), debugDescription: reason))
        }
    }
}

extension SequenceRule {
    /// The sequence rule schema contains only fixed field names and array offsets.
    static func codingPath(for fields: [String]) -> [FieldName] {
        fields.map { field in Int(field).map(FieldName.init(intValue:)) ?? FieldName(stringValue: field) }
    }

    func validateReferences(
        in phonemes: [Phoneme.ID: Phoneme], classes: [PhonemeClass.ID: PhonemeClass], moraicAnalysis: MoraicAnalysis?, path: [String]
    ) throws {
        try pattern.enumerated().forEach { offset, match in
            let field = path + ["pattern", String(offset), "value"]
            switch match {
            case let .id(id) where phonemes[id] == nil:
                throw LanguageConfigurationError.invalidField(languageID: nil, path: field, reason: "unknown phoneme with id `\(id)`")
            case let .memberOf(id) where classes[id] == nil:
                throw LanguageConfigurationError.invalidField(languageID: nil, path: field, reason: "unknown phoneme class with id `\(id)`")
            default: break
            }
        }
        if moraicAnalysis == nil {
            try output.enumerated().forEach { position, item in
                guard case let .specified(origins) = item.moras else { return }
                if let origin = origins.firstIndex(where: { $0 != .new }) {
                    throw LanguageConfigurationError.invalidField(
                        languageID: nil, path: path + ["output", String(position), "moras", "origins", String(origin)],
                        reason: "a source mora requires a declared moraic analysis"
                    )
                }
            }
        }
    }
}

private extension SequenceRule {
    /// Each new group belongs to this match alone, so its entire surface syllable is already known.
    static func validateNewSyllables(in output: [Output]) throws {
        var last: [Int: (index: Int, part: Syllable.Constituent)] = [:]
        var nuclei: Set<Int> = []
        try output.enumerated().forEach { index, item in
            guard case let .newSyllable(group, part) = item.placement else { return }
            if let previous = last[group] {
                if previous.index + 1 != index {
                    throw LanguageConfigurationError.invalidField(languageID: nil, path: ["output", String(index), "placement", "group"],
                                                                   reason: "new syllable group \(group) must be contiguous")
                }
                if previous.part.order > part.order {
                    throw LanguageConfigurationError.invalidField(languageID: nil, path: ["output", String(index), "placement", "constituent"],
                                                                   reason: "new syllable constituents must be in onset, nucleus, coda order")
                }
            }
            last[group] = (index, part)
            if part == .nucleus { nuclei.insert(group) }
        }
        if let missing = last.filter({ !nuclei.contains($0.key) }).min(by: { $0.value.index < $1.value.index }) {
            throw LanguageConfigurationError.invalidField(languageID: nil, path: ["output", String(missing.value.index), "placement", "constituent"],
                                                           reason: "new syllable group \(missing.key) must have a nucleus")
        }
    }
}

public extension SequenceRule.Output {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        try self.init(material: fields.decode(SequenceRule.Material.self, forKey: .material),
                      placement: fields.decode(SequenceRule.Placement.self, forKey: .placement),
                      moras: fields.decode(SequenceRule.Moras.self, forKey: .moras))
    }
}

private extension SequenceRule.Output {
    enum CodingKeys: String, CodingKey {
        case material, moras, placement
    }
}

fileprivate extension SequenceRule.Output {
    func validate(offsets: Range<Int>, path: [String]) throws {
        func check(_ offset: Int, _ field: [String]) throws {
            if !offsets.contains(offset) {
                throw LanguageConfigurationError.invalidField(languageID: nil, path: path + field,
                                                               reason: "input segment offset \(offset) is outside the matched pattern")
            }
        }

        switch material {
        case let .input(offset): try check(offset, ["material", "segment"])
        case let .phone(_, sources):
            var seen: Set<Int> = []
            try sources.enumerated().forEach { index, offset in
                let field = ["material", "sources", String(index)]
                try check(offset, field)
                if !seen.insert(offset).inserted {
                    throw LanguageConfigurationError.invalidField(languageID: nil, path: path + field, reason: "duplicate source offset \(offset)")
                }
            }
        }

        switch placement {
        case let .input(offset), let .inSyllable(of: offset, _): try check(offset, ["placement", "segment"])
        case let .newSyllable(group, _):
            if group < 0 {
                throw LanguageConfigurationError.invalidField(languageID: nil, path: path + ["placement", "group"], reason: "new syllable group must be nonnegative")
            }
        }

        switch moras {
        case let .inherit(offset): try check(offset, ["moras", "segment"])
        case let .specified(origins):
            try origins.enumerated().forEach { index, origin in
                switch origin {
                case let .input(segment, mora):
                    let field = ["moras", "origins", String(index)]
                    try check(segment, field + ["segment"])
                    if !(0..<MoraCount.three.rawValue).contains(mora) {
                        throw LanguageConfigurationError.invalidField(languageID: nil, path: path + field + ["mora"],
                                                                       reason: "source mora offset must be between 0 and 2")
                    }
                case .new: break
                }
            }
        }
    }
}
