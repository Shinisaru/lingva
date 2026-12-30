public extension SequenceRule.Material {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: SequenceField.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .input:
            try fields.allow([.segment])
            self = try .input(fields.decode(Int.self, forKey: .segment))
        case .phone:
            try fields.allow([.phone, .sources])
            self = try .phone(fields.decode(Phone.self, forKey: .phone), sources: fields.decode([Int].self, forKey: .sources))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: SequenceField.self)
        switch self {
        case let .input(offset):
            try fields.encode(Kind.input, forKey: .kind)
            try fields.encode(offset, forKey: .segment)
        case let .phone(phone, sources):
            try fields.encode(Kind.phone, forKey: .kind)
            try fields.encode(phone, forKey: .phone)
            try fields.encode(sources, forKey: .sources)
        }
    }
}

public extension SequenceRule.MoraOrigin {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: SequenceField.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .input:
            try fields.allow([.segment, .mora])
            self = try .input(segment: fields.decode(Int.self, forKey: .segment), mora: fields.decode(Int.self, forKey: .mora))
        case .new:
            try fields.allow([])
            self = .new
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: SequenceField.self)
        switch self {
        case let .input(segment, mora):
            try fields.encode(Kind.input, forKey: .kind)
            try fields.encode(segment, forKey: .segment)
            try fields.encode(mora, forKey: .mora)
        case .new:
            try fields.encode(Kind.new, forKey: .kind)
        }
    }
}

public extension SequenceRule.Moras {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: SequenceField.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .inherit:
            try fields.allow([.segment])
            self = try .inherit(fields.decode(Int.self, forKey: .segment))
        case .specified:
            try fields.allow([.origins])
            self = try .specified(fields.decode([SequenceRule.MoraOrigin].self, forKey: .origins))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: SequenceField.self)
        switch self {
        case let .inherit(offset):
            try fields.encode(Kind.inherit, forKey: .kind)
            try fields.encode(offset, forKey: .segment)
        case let .specified(origins):
            try fields.encode(Kind.specified, forKey: .kind)
            try fields.encode(origins, forKey: .origins)
        }
    }
}

public extension SequenceRule.Placement {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: SequenceField.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .inSyllable:
            try fields.allow([.segment, .constituent])
            self = try .inSyllable(of: fields.decode(Int.self, forKey: .segment), constituent: fields.decode(Syllable.Constituent.self, forKey: .constituent))
        case .input:
            try fields.allow([.segment])
            self = try .input(fields.decode(Int.self, forKey: .segment))
        case .newSyllable:
            try fields.allow([.group, .constituent])
            self = try .newSyllable(group: fields.decode(Int.self, forKey: .group), constituent: fields.decode(Syllable.Constituent.self, forKey: .constituent))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: SequenceField.self)
        switch self {
        case let .inSyllable(offset, constituent):
            try fields.encode(Kind.inSyllable, forKey: .kind)
            try fields.encode(offset, forKey: .segment)
            try fields.encode(constituent, forKey: .constituent)
        case let .input(offset):
            try fields.encode(Kind.input, forKey: .kind)
            try fields.encode(offset, forKey: .segment)
        case let .newSyllable(group, constituent):
            try fields.encode(Kind.newSyllable, forKey: .kind)
            try fields.encode(group, forKey: .group)
            try fields.encode(constituent, forKey: .constituent)
        }
    }
}

private extension SequenceRule.Material {
    enum Kind: String, Codable {
        case input, phone
    }
}

private extension SequenceRule.MoraOrigin {
    enum Kind: String, Codable {
        case input, new
    }
}

private extension SequenceRule.Moras {
    enum Kind: String, Codable {
        case inherit, specified
    }
}

private extension SequenceRule.Placement {
    enum Kind: String, Codable {
        case inSyllable, input, newSyllable
    }
}

private enum SequenceField: String, CodingKey {
    case constituent, group, kind, mora, origins, phone, segment, sources
}

private extension KeyedDecodingContainer where Key == SequenceField {
    func allow(_ payload: Set<Key>) throws {
        if let key = allKeys.first(where: { $0 != .kind && !payload.contains($0) }) {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "unexpected field \(key.stringValue) for this sequence rule variant")
        }
    }
}
