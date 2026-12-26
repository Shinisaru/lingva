import Foundation

/// A definite failure to derive or transcribe a segment at a zero-based input position.
public struct SurfaceRealizationError: Equatable, LocalizedError, Sendable {
    public enum Reason: Equatable, Error, Sendable {
        case conflictingWrites(feature: SurfaceFeature, values: Set<SurfaceFeatureValue>)
        case inapplicableFeature(feature: SurfaceFeature, id: Phoneme.ID)
        case missingDonor(feature: SurfaceFeature, selector: AllophonicRule.Neighbour)
        case transcriptionUnavailable(
            kind: Phoneme.Kind, nasality: Phoneme.Nasality, phonation: Phoneme.Phonation,
            quantity: Phoneme.SegmentalQuantity, issue: TranscriptionIssue
        )
        case unspecifiedDonor(feature: SurfaceFeature, id: Phoneme.ID)
    }

    public enum TranscriptionIssue: Equatable, Sendable {
        case unmarkedQuantity, unspecifiedAspiration, unspecifiedNasality, unspecifiedPhonation, unsupportedDescription
    }

    public let index: Int
    public let reason: Reason
    public let target: Phoneme.ID

    public init(target: Phoneme.ID, index: Int, reason: Reason) {
        self.index = index
        self.reason = reason
        self.target = target
    }

    public var errorDescription: String? {
        let location = "phoneme `\(target)` at input position \(index)"
        switch reason {
        case let .conflictingWrites(feature, values):
            let options = values.map { $0.sortKey.joined(separator: " ") }.sorted().joined(separator: ", ")
            return "conflicting \(feature.rawValue) assignments for \(location): \(options)"
        case let .inapplicableFeature(feature, id):
            return "phoneme `\(id)` has no \(feature.rawValue) feature when realizing \(location)"
        case let .missingDonor(feature, selector):
            return "\(location) needs a \(selector.direction.rawValue) neighbour in \(selector.domain.rawValue) to copy \(feature.rawValue)"
        case let .transcriptionUnavailable(_, _, _, _, issue):
            return "cannot transcribe \(location): \(issue.description)"
        case let .unspecifiedDonor(feature, id):
            return "phoneme `\(id)` leaves \(feature.rawValue) unspecified when realizing \(location)"
        }
    }
}

private extension SurfaceRealizationError.TranscriptionIssue {
    var description: String {
        switch self {
        case .unmarkedQuantity: "quantity is unmarked"
        case .unspecifiedAspiration: "aspiration is unspecified"
        case .unspecifiedNasality: "nasality is unspecified"
        case .unspecifiedPhonation: "phonation is unspecified"
        case .unsupportedDescription: "the surface description has no supported transcription"
        }
    }
}
