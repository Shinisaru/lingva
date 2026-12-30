struct DescriptionSpellingConventionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case alternatives, conditions, entryIDs, exceptions, id, systemID
    }

    private let alternatives: [StrictConfigurationRecord<DescriptionSpellingAlternativeRecord>]
    private let conditions: [String: String]
    private let entryIDs: Set<String>?
    private let exceptions: [StrictConfigurationRecord<DescriptionSpellingExceptionRecord>]
    private let id: String
    private let systemID: String

    init(_ convention: WritingDescription.SpellingConvention) {
        alternatives = convention.alternatives.map { .init(.init($0)) }
        conditions = convention.conditions
        entryIDs = convention.entryIDs
        exceptions = convention.exceptions.map { .init(.init($0)) }
        id = convention.id
        systemID = convention.systemID
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        alternatives = try fields.decode([StrictConfigurationRecord<DescriptionSpellingAlternativeRecord>].self, forKey: .alternatives)
        do {
            conditions = try fields.decode([String: String].self, forKey: .conditions)
        } catch let error as DecodingError {
            throw error.preservingLiteralKey(at: fields.codingPath.count + 1)
        }
        entryIDs = try fields.contains(.entryIDs) && !fields.decodeNil(forKey: .entryIDs)
            ? fields.decodeUniqueSet(of: String.self, forKey: .entryIDs) : nil
        exceptions = try fields.decode([StrictConfigurationRecord<DescriptionSpellingExceptionRecord>].self, forKey: .exceptions)
        id = try fields.decode(String.self, forKey: .id)
        systemID = try fields.decode(String.self, forKey: .systemID)
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(alternatives, forKey: .alternatives)
        try fields.encode(conditions, forKey: .conditions)
        try fields.encodeIfPresent(entryIDs?.sorted(), forKey: .entryIDs)
        try fields.encode(exceptions, forKey: .exceptions)
        try fields.encode(id, forKey: .id)
        try fields.encode(systemID, forKey: .systemID)
    }

    func makeConvention(languageID: Language.ID) -> WritingDescription.SpellingConvention {
        .init(id: id, languageID: languageID, systemID: systemID, entryIDs: entryIDs, conditions: conditions,
              alternatives: alternatives.map { $0.value.makeAlternative() }, exceptions: exceptions.map { $0.value.makeException() })
    }
}

struct DescriptionStoredAlignmentRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case groups, linkID, target
    }

    private let groups: [StrictConfigurationRecord<DescriptionSpellingGroupRecord>]
    private let linkID: String
    private let target: StrictConfigurationRecord<DescriptionSpellingAddressRecord>

    init(_ record: WritingDescription.StoredAlignment) {
        groups = record.alignment.groups.map { .init(.init($0)) }
        linkID = record.alignment.linkID
        target = .init(.init(record.target))
    }

    func makeAlignment(languageID: Language.ID) -> WritingDescription.StoredAlignment {
        .init(alignment: .init(languageID: languageID, linkID: linkID, groups: groups.map { $0.value.makeGroup() }),
              target: target.value.address)
    }
}

private struct DescriptionSpellingAddressRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case grammaticalWordID, kind, readingID
    }

    enum Kind: String, Codable {
        case direct, reading
    }

    let address: WritingDescription.StoredAlignment.Target

    init(_ address: WritingDescription.StoredAlignment.Target) {
        self.address = address
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .direct:
            try [CodingKeys.grammaticalWordID, .readingID].forEach { key in
                if fields.contains(key) {
                    throw DecodingError.dataCorruptedError(forKey: key, in: fields, debugDescription: "a direct alignment has no reading or word target")
                }
            }
            address = .direct
        case .reading:
            address = .reading(readingID: try fields.decode(String.self, forKey: .readingID),
                               grammaticalWordID: try fields.decode(String.self, forKey: .grammaticalWordID))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch address {
        case .direct:
            try fields.encode(Kind.direct, forKey: .kind)
        case let .reading(readingID, wordID):
            try fields.encode(Kind.reading, forKey: .kind)
            try fields.encode(readingID, forKey: .readingID)
            try fields.encode(wordID, forKey: .grammaticalWordID)
        }
    }
}

private struct DescriptionSpellingAlternativeRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case target, unitTexts
    }

    let target: StrictConfigurationRecord<DescriptionSpellingTargetRecord>
    let unitTexts: [String]

    init(_ alternative: WritingDescription.SpellingConvention.Alternative) {
        target = .init(.init(alternative.target))
        unitTexts = alternative.unitTexts
    }

    func makeAlternative() -> WritingDescription.SpellingConvention.Alternative {
        .init(unitTexts: unitTexts, target: target.value.target)
    }
}

private struct DescriptionSpellingExceptionRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case alternatives, entryID, id, linkID
    }

    let alternatives: [StrictConfigurationRecord<DescriptionSpellingAlternativeRecord>]
    let entryID: String
    let id: String
    let linkID: String

    init(_ exception: WritingDescription.SpellingConvention.Exception) {
        alternatives = exception.alternatives.map { .init(.init($0)) }
        entryID = exception.entryID
        id = exception.id
        linkID = exception.linkID
    }

    func makeException() -> WritingDescription.SpellingConvention.Exception {
        .init(id: id, entryID: entryID, linkID: linkID, alternatives: alternatives.map { $0.value.makeAlternative() })
    }
}

private struct DescriptionSpellingGroupRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case target, unitPositions
    }

    let target: StrictConfigurationRecord<DescriptionSpellingGroupTargetRecord>
    let unitPositions: [Int]

    init(_ group: WritingDescription.SpellingAlignment.Group) {
        target = .init(.init(group.target))
        unitPositions = group.unitPositions
    }

    func makeGroup() -> WritingDescription.SpellingAlignment.Group {
        .init(unitPositions: unitPositions, target: target.value.target)
    }
}

private struct DescriptionSpellingGroupTargetRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case kind, spans
    }

    let target: WritingDescription.SpellingAlignment.Target

    init(_ target: WritingDescription.SpellingAlignment.Target) {
        self.target = target
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        switch try fields.decode(DescriptionSpellingTargetKind.self, forKey: .kind) {
        case .segments:
            let spans = try fields.decode([StrictConfigurationRecord<DescriptionSpellingSpanRecord>].self, forKey: .spans)
            target = .segments(spans.map { $0.value.span })
        case .silent:
            if fields.contains(.spans) {
                throw DecodingError.dataCorruptedError(forKey: .spans, in: fields, debugDescription: "a silent target has no segment spans")
            }
            target = .silent
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch target {
        case let .segments(spans):
            try fields.encode(DescriptionSpellingTargetKind.segments, forKey: .kind)
            try fields.encode(spans.map { StrictConfigurationRecord(DescriptionSpellingSpanRecord($0)) }, forKey: .spans)
        case .silent:
            try fields.encode(DescriptionSpellingTargetKind.silent, forKey: .kind)
        }
    }
}

private struct DescriptionSpellingSpanRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case formIndex, linkID, segments
    }

    let span: WritingDescription.SpellingAlignment.SegmentSpan

    init(_ span: WritingDescription.SpellingAlignment.SegmentSpan) {
        self.span = span
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let bounds = try fields.decode([Int].self, forKey: .segments)
        if bounds.count != 2 || bounds[0] < 0 || bounds[0] >= bounds[1] {
            throw DecodingError.dataCorruptedError(
                forKey: .segments, in: fields, debugDescription: "segment range must have two nonnegative bounds in increasing order"
            )
        }
        span = .init(linkID: try fields.decode(String.self, forKey: .linkID), formIndex: try fields.decode(Int.self, forKey: .formIndex),
                     segments: bounds[0]..<bounds[1])
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(span.formIndex, forKey: .formIndex)
        try fields.encode(span.linkID, forKey: .linkID)
        try fields.encode([span.segments.lowerBound, span.segments.upperBound], forKey: .segments)
    }
}

private enum DescriptionSpellingTargetKind: String, Codable {
    case segments, silent
}

private struct DescriptionSpellingTargetRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case kind, phonemeIDs
    }

    let target: WritingDescription.SpellingConvention.Target

    init(_ target: WritingDescription.SpellingConvention.Target) {
        self.target = target
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        switch try fields.decode(DescriptionSpellingTargetKind.self, forKey: .kind) {
        case .segments: target = .segments(try fields.decode([String].self, forKey: .phonemeIDs))
        case .silent:
            if fields.contains(.phonemeIDs) {
                throw DecodingError.dataCorruptedError(forKey: .phonemeIDs, in: fields, debugDescription: "a silent target has no phoneme IDs")
            }
            target = .silent
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch target {
        case let .segments(ids):
            try fields.encode(DescriptionSpellingTargetKind.segments, forKey: .kind)
            try fields.encode(ids, forKey: .phonemeIDs)
        case .silent:
            try fields.encode(DescriptionSpellingTargetKind.silent, forKey: .kind)
        }
    }
}
