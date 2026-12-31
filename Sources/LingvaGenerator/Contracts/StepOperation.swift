import Foundation

/// A checked request for one operation. Use an empty JSON object for the current settings.
public enum StepOperation: Sendable {
    private struct FamilyInput: Codable {
        let counts: RootCounts?
        let sourceID: String?
        let variant: String?
    }

    case run(GenerationRequest, Variation)
    case save(URL)

    public init(step: GenerationStep, input: Data) throws {
        if step.id != "taxonomy.families" {
            throw GenerationError(
                "unsupportedStep", category: .prerequisite, operation: "run", path: ["step"],
                reason: "Step \(step.path) has no input handler.", action: "Choose an available operation."
            )
        }
        let fields = try GeneratorJSON.decode(FamilyInput.self, from: input)
        let source: SourceID?
        do {
            source = try fields.sourceID.map(SourceID.init(rawValue:))
        } catch {
            throw GenerationError.invalid("sourceID", "Use the source ID returned by project inspection.")
        }
        let request = try GenerationRequest(sourceID: source, counts: fields.counts)
        self = .run(request, try Variation(decimal: fields.variant))
    }
}

public struct GenerationRequest: Codable, Equatable, Sendable {
    public let counts: RootCounts?
    public let sourceID: SourceID?

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            sourceID: fields.decodeIfPresent(SourceID.self, forKey: .sourceID),
            counts: fields.decodeIfPresent(RootCounts.self, forKey: .counts)
        )
    }

    public init(sourceID: SourceID?, counts: RootCounts?) throws {
        self.init(uncheckedSourceID: sourceID, counts: counts)
        try validate()
    }

    private init(uncheckedSourceID: SourceID?, counts: RootCounts?) {
        self.counts = counts
        self.sourceID = uncheckedSourceID
    }

    public static func families() -> Self {
        Self(uncheckedSourceID: nil, counts: nil)
    }

    /// The project checks a supplied override when it runs the request.
    public static func families(for source: SourceID, counts: RootCounts? = nil) -> Self {
        Self(uncheckedSourceID: source, counts: counts)
    }

    public func validate() throws {
        guard let counts else { return }
        if sourceID == nil {
            throw GenerationError.invalid("sourceID", "A count override requires a single source ID.")
        }
        do {
            try counts.validate()
        } catch let error as GenerationError {
            let path: [String]
            switch counts {
            case .automatic: path = ["counts", "automatic", "breadth"]
            case .exact: path = ["counts", "exact"]
            }
            throw GenerationError(
                error.code, operation: "run", ownerID: sourceID?.rawValue, path: path,
                reason: error.reason, action: error.action
            )
        }
    }
}

public enum Variation: Codable, Equatable, Sendable {
    case current
    case alternative(UInt64)

    public func validate() throws {
        if self == .alternative(0) {
            throw GenerationError.invalid("variant", "Use a positive variant or omit it to reuse the current one.")
        }
    }
}

private extension Variation {
    init(decimal: String?) throws {
        guard let decimal else {
            self = .current
            return
        }
        guard decimal.utf8.allSatisfy({ (48...57).contains($0) }), let value = UInt64(decimal) else {
            throw GenerationError.invalid("variant", "Use unsigned decimal digits in a string within UInt64 range.")
        }
        self = .alternative(value)
        try validate()
    }
}
