struct DescriptionWritingRecord: ConfigurationRecord {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case alignments, conventions, links, readingIDs, systems
    }

    static let introducedFields: [(CodingKeys, Int)] = [
        (.alignments, LanguageConfiguration.writingPersistenceVersion),
        (.conventions, LanguageConfiguration.writingPersistenceVersion)
    ]
    static let nonnullOptionalFields: [CodingKeys] = [.alignments, .conventions]

    let readingIDs: [String]

    private let alignments: [StrictConfigurationRecord<DescriptionStoredAlignmentRecord>]?
    private let conventions: [StrictConfigurationRecord<DescriptionSpellingConventionRecord>]?
    private let links: [StrictConfigurationRecord<Link>]
    private let systems: [StrictConfigurationRecord<System>]

    init(_ writing: WritingDescription) {
        alignments = writing.alignments.isEmpty ? nil : writing.alignments.map { .init(.init($0)) }
        conventions = writing.conventions.isEmpty ? nil : writing.conventions.map { .init(.init($0)) }
        links = writing.links.map { StrictConfigurationRecord(Link($0)) }
        readingIDs = writing.readings.map(\.id)
        systems = writing.systems.map { StrictConfigurationRecord(System($0)) }
    }

    func makeWriting(languageID: Language.ID, readings: [PreparedGrammaticalReading]) -> WritingDescription {
        WritingDescription(
            languageID: languageID, systems: systems.map { $0.value.writingSystem }, readings: readings,
            links: links.map { $0.value.writingLink },
            conventions: conventions?.map { $0.value.makeConvention(languageID: languageID) } ?? [],
            alignments: alignments?.map { $0.value.makeAlignment(languageID: languageID) } ?? []
        )
    }
}

private extension DescriptionWritingRecord {
    struct Link: ConfigurationRecord {
        enum CodingKeys: String, CodingKey, CaseIterable {
            case context, grammaticalReadingID, id, spellingID, spokenFormIDs, systemID
        }

        let context: String?
        let grammaticalReadingID: String?
        let id: String
        let spellingID: String
        let spokenFormIDs: [String]?
        let systemID: String

        init(_ value: WritingDescription.Link) {
            context = value.context
            grammaticalReadingID = value.grammaticalReadingID
            id = value.id
            spellingID = value.spellingID
            spokenFormIDs = value.spokenFormIDs
            systemID = value.systemID
        }

        var writingLink: WritingDescription.Link {
            .init(id: id, systemID: systemID, spellingID: spellingID, spokenFormIDs: spokenFormIDs,
                  grammaticalReadingID: grammaticalReadingID, context: context)
        }
    }

    struct Spelling: ConfigurationRecord {
        enum CodingKeys: String, CodingKey, CaseIterable {
            case id, text, unitIDs
        }

        let id: String
        let text: String
        let unitIDs: [String]?

        init(_ value: WritingSystem.Spelling) {
            id = value.id
            text = value.text
            unitIDs = value.unitIDs
        }

        var writingSpelling: WritingSystem.Spelling { .init(id: id, text: text, unitIDs: unitIDs) }
    }

    struct System: ConfigurationRecord {
        enum CodingKeys: String, CodingKey, CaseIterable {
            case direction, id, spellings, units
        }

        enum Direction: String, Codable {
            case leftToRight, rightToLeft
        }

        let direction: Direction?
        let id: String
        let spellings: [StrictConfigurationRecord<Spelling>]
        let units: [StrictConfigurationRecord<Unit>]

        init(_ value: WritingSystem) {
            switch value.direction {
            case .leftToRight: direction = .leftToRight
            case .rightToLeft: direction = .rightToLeft
            case nil: direction = nil
            }
            id = value.id
            spellings = value.spellings.map { StrictConfigurationRecord(Spelling($0)) }
            units = value.units.map { StrictConfigurationRecord(Unit($0)) }
        }

        var writingSystem: WritingSystem {
            let displayDirection: WritingSystem.Direction? = switch direction {
            case .leftToRight: .leftToRight
            case .rightToLeft: .rightToLeft
            case nil: nil
            }
            return .init(id: id, direction: displayDirection, units: units.map { $0.value.writingUnit },
                         spellings: spellings.map { $0.value.writingSpelling })
        }
    }

    struct Unit: ConfigurationRecord {
        enum CodingKeys: String, CodingKey, CaseIterable {
            case id, text
        }

        let id: String
        let text: String

        init(_ value: WritingSystem.Unit) {
            id = value.id
            text = value.text
        }

        var writingUnit: WritingSystem.Unit { .init(id: id, text: text) }
    }
}
