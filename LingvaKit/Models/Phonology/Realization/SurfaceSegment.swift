import Foundation

/// A working copy of the inventory features for one occurrence.
struct SurfaceSegment {
    private let phonation: Phoneme.Phonation
    private var kind: Phoneme.Kind
    private var nasality: Phoneme.Nasality
    private var quantity: Phoneme.SegmentalQuantity

    init(_ phoneme: Phoneme) {
        kind = phoneme.kind
        nasality = phoneme.nasality
        phonation = phoneme.phonation
        quantity = phoneme.quantity
    }

    static func realize(
        target: Phoneme, index: Int, operations: [AllophonicRule.FeatureChange.Operation],
        profile: SurfaceProfile, donor: (AllophonicRule.Neighbour) -> Phoneme?
    ) throws(SurfaceRealizationError) -> Phone {
        do throws(SurfaceRealizationError.Reason) {
            // Order only chooses which failure to report if several reads are impossible.
            let ordered = operations.sorted { $0.sortKey.lexicographicallyPrecedes($1.sortKey) }
            let values = try ordered.map { operation throws(SurfaceRealizationError.Reason) -> SurfaceFeatureValue? in
                switch operation {
                case let .set(value): return value
                case let .copy(feature, selector):
                    guard let source = donor(selector) else { throw .missingDonor(feature: feature, selector: selector) }
                    return try SurfaceSegment(source).copiedValue(for: feature, from: source.id)
                case .copyFromTrigger:
                    // Triggered rules use the complete-word evaluator and cannot apply in isolation.
                    return nil
                }
            }

            var segment = SurfaceSegment(target)
            try segment.apply(Set(values.compactMap { $0 }), to: target.id)
            return try segment.transcribe(using: profile)
        } catch {
            throw SurfaceRealizationError(target: target.id, index: index, reason: error)
        }
    }

    func copiedValue(for feature: SurfaceFeature, from id: Phoneme.ID) throws(SurfaceRealizationError.Reason) -> SurfaceFeatureValue {
        guard let value = value(for: feature) else { throw .inapplicableFeature(feature: feature, id: id) }
        if !value.isConcrete { throw .unspecifiedDonor(feature: feature, id: id) }
        return value
    }

    func phoneme(id: Phoneme.ID) -> Phoneme {
        Phoneme(id: id, kind: kind, phonation: phonation, nasality: nasality, quantity: quantity)
    }

    func value(for feature: SurfaceFeature) -> SurfaceFeatureValue? {
        switch feature {
        case .nasality: return .nasality(nasality)
        case .primaryPlaces:
            switch kind {
            case let .consonant(consonant): return .primaryPlaces(consonant.primaryPlaces)
            case .vowel: return nil
            }
        case .quantity: return .quantity(quantity)
        }
    }
}

extension SurfaceSegment {
    mutating func apply(_ writes: Set<SurfaceFeatureValue>, to target: Phoneme.ID) throws(SurfaceRealizationError.Reason) {
        let groups = Dictionary(grouping: writes, by: \.feature)
        if let conflict = groups.filter({ $0.value.count > 1 }).min(by: { $0.key.rawValue < $1.key.rawValue }) {
            throw .conflictingWrites(feature: conflict.key, values: Set(conflict.value))
        }

        switch groups[.nasality]?.first {
        case let .nasality(value): nasality = value
        default: break
        }
        switch groups[.quantity]?.first {
        case let .quantity(value): quantity = value
        default: break
        }
        switch groups[.primaryPlaces]?.first {
        case let .primaryPlaces(places):
            guard case let .consonant(consonant) = kind, let first = places.first else {
                throw .inapplicableFeature(feature: .primaryPlaces, id: target)
            }
            kind = .consonant(Consonant(
                manner: consonant.manner, primaryPlace: first, additionalPrimaryPlaces: places,
                secondaryArticulations: consonant.secondaryArticulations, airstream: consonant.airstream,
                aspiration: consonant.aspiration, gestureTiming: consonant.gestureTiming
            ))
        default: break
        }
    }

    func transcribe(using profile: SurfaceProfile) throws(SurfaceRealizationError.Reason) -> Phone {
        if !profile.overrides.isEmpty {
            let values = Set(profile.features.compactMap(value(for:)))
            if let row = profile.overrides.first(where: { $0.values == values }) { return row.phone }
        }

        func failure(_ issue: SurfaceRealizationError.TranscriptionIssue) -> SurfaceRealizationError.Reason {
            .transcriptionUnavailable(kind: kind, nasality: nasality, phonation: phonation, quantity: quantity, issue: issue)
        }

        if phonation == .unspecified { throw failure(.unspecifiedPhonation) }
        if nasality == .unspecified { throw failure(.unspecifiedNasality) }
        if quantity == .unmarked { throw failure(.unmarkedQuantity) }
        guard phonation == .modal, quantity == .short || quantity == .long else { throw failure(.unsupportedDescription) }

        let stem: String
        switch kind {
        case let .consonant(consonant):
            if consonant.aspiration == .unspecified { throw failure(.unspecifiedAspiration) }
            guard let base = nasalBase(consonant) else { throw failure(.unsupportedDescription) }
            stem = base
        case let .vowel(vowel):
            guard let base = vowelBase(vowel) else { throw failure(.unsupportedDescription) }
            stem = nasality == .nasal ? base + "\u{0303}" : base
        }

        let transcription = quantity == .long ? stem + "ː" : stem
        return Phone(transcription.precomposedStringWithCanonicalMapping)
    }
}

private extension SurfaceSegment {
    func nasalBase(_ consonant: Consonant) -> String? {
        guard nasality == .nasal, consonant.manner == .stop, consonant.airstream == .pulmonicEgressive,
              consonant.aspiration == .unaspirated, consonant.gestureTiming.isEmpty,
              consonant.secondaryArticulations.isEmpty, consonant.primaryPlaces.count == 1 else { return nil }
        switch consonant.primaryPlaces.first {
        case .alveolar: return "n"
        case .bilabial: return "m"
        case .labiodental: return "ɱ"
        case .velar: return "ŋ"
        default: return nil
        }
    }

    func vowelBase(_ vowel: Vowel) -> String? {
        let quality = vowel.initialQuality
        guard vowel.subsequentQualities.isEmpty, quality.tongueRoot == .unmarked else { return nil }
        switch (quality.height, quality.backness, quality.rounding) {
        case (.open, .front, .unrounded): return "a"
        case (.close, .front, .unrounded): return "i"
        case (.close, .back, .rounded): return "u"
        default: return nil
        }
    }
}
