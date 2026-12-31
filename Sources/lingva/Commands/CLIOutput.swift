import LingvaGenerator

enum CLIOutput: Encodable {
    case catalogue([GenerationStep])
    case help
    case report(Report)
    case review(Review)
    case snapshot(Snapshot)

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .catalogue(let steps): try container.encode(steps.map(StepFields.init))
        case .help: try container.encode(Self.usage)
        case .report(let report): try container.encode(report)
        case .review(let review): try container.encode(ReviewFields(review))
        case .snapshot(let snapshot): try container.encode(SnapshotFields(snapshot))
        }
    }
}

private extension CLIOutput {
    struct ChangeFields: Encodable {
        let content: ChangeContent
        let decision: Decision?
        let id: ChangeID
    }

    struct ChangeContent: Encodable {
        struct Variant: Encodable {
            let after: String
            let before: String
            let source: SourceID
        }

        private enum CodingKeys: String, CodingKey { case variant }

        let value: ReviewedChange
    }

    struct ReviewFields: Encodable {
        let affectedTargets: [TargetID]
        let changes: [ChangeFields]
        let findings: [Finding]
        let id: ReviewID
        let sources: [ReviewSourceFields]?
        let token: ReviewToken

        init(_ value: Review) {
            affectedTargets = value.affectedTargets
            changes = value.changes.map { ChangeFields(content: ChangeContent(value: $0.content), decision: $0.decision, id: $0.id) }
            findings = value.findings
            id = value.id
            sources = value.sources?.map(ReviewSourceFields.init)
            token = value.token
        }
    }

    struct ReviewSourceFields: Encodable {
        let counts: RootCounts
        let id: SourceID
        let protectedIDs: [LineageID]
        let variant: String

        init(_ value: ReviewSource) {
            counts = value.counts
            id = value.id
            protectedIDs = value.protectedIDs
            variant = String(value.variant)
        }
    }

    struct SnapshotFields: Encodable {
        let pending: [ReviewID]
        let pins: VersionPins
        let projectID: ProjectID
        let revision: UInt64
        let seed: String
        let sources: [SourceFields]
        let stages: [StageID]
        let targets: [TargetID]

        init(_ value: Snapshot) {
            pending = value.pending
            pins = value.pins
            projectID = value.projectID
            revision = value.revision
            seed = String(value.seed)
            sources = value.sources.map(SourceFields.init)
            stages = value.stages
            targets = value.targets
        }
    }

    struct SourceFields: Encodable {
        let creationOrdinal: UInt64
        let id: SourceID
        let lineages: [Lineage]
        let specification: SourceSpec
        let variant: String

        init(_ value: SourceSnapshot) {
            creationOrdinal = value.creationOrdinal
            id = value.id
            lineages = value.lineages
            specification = value.specification
            variant = String(value.variant)
        }
    }

    struct StepFields: Encodable {
        let id: String
        let inputGuide: String
        let path: String
        let title: String

        init(_ value: GenerationStep) {
            id = value.id
            inputGuide = value.inputGuide
            path = value.path
            title = value.title
        }
    }

    static var usage: [String] {
        [
            "lingva list",
            "lingva create PROJECT --seed SEED [--sources FILE]",
            "lingva inspect PROJECT",
            "lingva run STEP PROJECT [--input FILE]",
            "lingva review PROJECT --id REVIEW_ID",
            "lingva edit PROJECT --input FILE",
            "lingva decide PROJECT --token TOKEN --input FILE",
            "lingva apply PROJECT --token TOKEN",
            "lingva accept PROJECT --token TOKEN",
            "lingva discard PROJECT --token TOKEN"
        ]
    }
}

private extension CLIOutput.ChangeContent {
    func encode(to encoder: any Encoder) throws {
        switch value {
        case .variant(let before, let after, let source):
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(Variant(after: String(after), before: String(before), source: source), forKey: .variant)
        default:
            try value.encode(to: encoder)
        }
    }
}
