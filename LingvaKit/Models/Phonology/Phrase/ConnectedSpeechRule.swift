/// An edit at an adjacent word juncture with an empty receiving onset.
public struct ConnectedSpeechRule: Codable, Equatable, Identifiable, Sendable {
    public enum Edit: Codable, Equatable, Sendable {
        /// Remove a coda-free final syllable with this sole nucleus and move its onset.
        case elideNucleus(Phone)
        /// Realize a phone licensed by the preceding form in the receiving onset.
        case insertOnset(Phone)
        /// Move the final coda occurrence. A nil phone leaves its identity unrestricted.
        case moveCoda(Phone?)
    }

    public enum FormSelection: Codable, Equatable, Sendable {
        case any
        case excluding(Set<PhonologicalForm.ID>)
        case only(Set<PhonologicalForm.ID>)
    }

    private enum CodingKeys: String, CodingKey {
        case edit, following, id, level, preceding
    }

    public let edit: Edit
    public let following: FormSelection
    public let id: String
    public let level: String?
    public let preceding: FormSelection

    public init(
        id: String, edit: Edit, preceding: FormSelection = .any, following: FormSelection = .any, level: String? = nil
    ) throws {
        if id.isEmpty { throw Self.invalid(["id"], "empty connected speech rule ID") }
        if level?.isEmpty == true { throw Self.invalid(["level"], "empty phrasing level") }
        if let reason = preceding.formIssue { throw Self.invalid(["preceding", "forms"], reason) }
        if let reason = following.formIssue { throw Self.invalid(["following", "forms"], reason) }
        self.edit = edit
        self.following = following
        self.id = id
        self.level = level
        self.preceding = preceding
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, onFormReference: { _, _ in })
    }

    init(from decoder: Decoder, onFormReference: @escaping (PhonologicalForm.ID, [CodingKey]) -> Void) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        do {
            try self.init(
                id: fields.decode(String.self, forKey: .id), edit: fields.decode(Edit.self, forKey: .edit),
                preceding: FormSelection(from: fields.superDecoder(forKey: .preceding), onFormReference: onFormReference),
                following: FormSelection(from: fields.superDecoder(forKey: .following), onFormReference: onFormReference),
                level: fields.decodeIfPresent(String.self, forKey: .level)
            )
        } catch LanguageConfigurationError.invalidField(_, let path, let reason) {
            throw DecodingError.dataCorrupted(.init(codingPath: fields.codingPath + FieldName.indexedPath(path), debugDescription: reason))
        }
    }
}

public extension ConnectedSpeechRule.Edit {
    init(from decoder: Decoder) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        switch try fields.decode(Kind.self, forKey: .kind) {
        case .elideNucleus: self = .elideNucleus(try fields.decode(Phone.self, forKey: .phone))
        case .insertOnset: self = .insertOnset(try fields.decode(Phone.self, forKey: .phone))
        case .moveCoda: self = .moveCoda(try fields.decodeIfPresent(Phone.self, forKey: .phone))
        }
    }

    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        let kind: Kind = switch self {
        case .elideNucleus: .elideNucleus
        case .insertOnset: .insertOnset
        case .moveCoda: .moveCoda
        }
        try fields.encode(kind, forKey: .kind)
        try fields.encodeIfPresent(phone, forKey: .phone)
    }
}

public extension ConnectedSpeechRule.FormSelection {
    init(from decoder: Decoder) throws {
        try self.init(from: decoder, onFormReference: { _, _ in })
    }

    func encode(to encoder: Encoder) throws {
        if let reason = formIssue {
            throw EncodingError.invalidValue(self, .init(codingPath: encoder.codingPath + [CodingKeys.forms], debugDescription: reason))
        }
        var fields = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .any:
            try fields.encode(Kind.any, forKey: .kind)
        case let .excluding(ids):
            try fields.encode(ids.sorted(), forKey: .forms)
            try fields.encode(Kind.excluding, forKey: .kind)
        case let .only(ids):
            try fields.encode(ids.sorted(), forKey: .forms)
            try fields.encode(Kind.only, forKey: .kind)
        }
    }
}

extension ConnectedSpeechRule.FormSelection {
    init(from decoder: Decoder, onFormReference: @escaping (PhonologicalForm.ID, [CodingKey]) -> Void) throws {
        let fields = try decoder.strictContainer(keyedBy: CodingKeys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        if kind == .any {
            if fields.contains(.forms) {
                throw DecodingError.dataCorruptedError(forKey: .forms, in: fields, debugDescription: "an unrestricted selection has no form IDs")
            }
            self = .any
            return
        }
        let ids = try fields.decodeUniqueSet(of: String.self, forKey: .forms, duplicateDescription: "duplicate phonological form ID") { item in
            let id = try String(from: item)
            onFormReference(id, item.codingPath)
            return id
        }
        if ids.isEmpty {
            throw DecodingError.dataCorruptedError(forKey: .forms, in: fields, debugDescription: "a restricted selection requires form IDs")
        }
        self = kind == .only ? .only(ids) : .excluding(ids)
    }

    var formIDs: Set<PhonologicalForm.ID> {
        switch self {
        case .any: []
        case let .excluding(ids), let .only(ids): ids
        }
    }

    func contains(_ id: PhonologicalForm.ID) -> Bool {
        switch self {
        case .any: true
        case let .excluding(ids): !ids.contains(id)
        case let .only(ids): ids.contains(id)
        }
    }
}

private extension ConnectedSpeechRule {
    static func invalid(_ path: [String], _ reason: String) -> LanguageConfigurationError {
        .invalidField(languageID: nil, path: path, reason: reason)
    }
}

private extension ConnectedSpeechRule.Edit {
    enum CodingKeys: String, CodingKey { case kind, phone }
    enum Kind: String, Codable { case elideNucleus, insertOnset, moveCoda }

    var phone: Phone? {
        switch self {
        case let .elideNucleus(phone), let .insertOnset(phone): phone
        case let .moveCoda(phone): phone
        }
    }
}

private extension ConnectedSpeechRule.FormSelection {
    enum CodingKeys: String, CodingKey { case forms, kind }
    enum Kind: String, Codable { case any, excluding, only }

    var formIssue: String? {
        switch self {
        case .any: nil
        case let .excluding(ids), let .only(ids):
            ids.isEmpty ? "a restricted selection requires form IDs" : nil
        }
    }
}
