public extension WritingDescription {
    /// An authored alignment for a speech link or for one word occurrence in its linked reading.
    struct SpellingAlignment: Equatable, Sendable {
        public struct Group: Equatable, Sendable {
            public let target: Target
            /// Positions in the linked spelling's written unit sequence, in logical storage order.
            public let unitPositions: [Int]

            public init(unitPositions: [Int], target: Target) {
                self.target = target
                self.unitPositions = unitPositions
            }
        }

        public struct SegmentSpan: Equatable, Sendable {
            /// Zero-based position in the link's explicit spoken form sequence.
            public let formIndex: Int
            /// Identifies the speech link within the alignment's variety.
            public let linkID: String
            /// Half-open underlying segment offsets in this form, counting onset, nucleus and coda in syllable order.
            public let segments: Range<Int>

            public init(linkID: String, formIndex: Int, segments: Range<Int>) {
                self.formIndex = formIndex
                self.linkID = linkID
                self.segments = segments
            }
        }

        public enum Target: Equatable, Sendable {
            case segments([SegmentSpan])
            case silent
        }

        /// Groups are supplied by the caller. Positions absent from the groups have unspecified correspondence.
        public let groups: [Group]
        public let languageID: Language.ID
        public let linkID: String

        public init(languageID: Language.ID, linkID: String, groups: [Group]) {
            self.groups = groups
            self.languageID = languageID
            self.linkID = linkID
        }
    }

    /// Validates positions and exclusive claims within the link's explicit speech sequence.
    /// A joint link can use its explicit speech sequence. A reading-only link has no direct target.
    func validateAlignment(_ alignment: SpellingAlignment, in language: Language) throws {
        try validateDirectAlignmentBinding(alignment, in: language)
        guard let linkIndex = links.firstIndex(where: { $0.id == alignment.linkID }) else {
            throw ValidationError(path: ["linkID"], reason: "unknown writing link")
        }
        let link = links[linkIndex]
        let spelling = systems.first(where: { $0.id == link.systemID })?.spellings.first(where: { $0.id == link.spellingID })
        let target = try Self.directAlignmentCoordinates(for: link, unitIndices: spelling?.unitIDs?.indices)
        try Self.validateResolvedAlignment(alignment, unitIndices: target.units, formIDs: target.forms, linkIndex: linkIndex, in: language)
    }
}

extension WritingDescription {
    static func alignmentSegmentCounts(
        for formIDs: [PhonologicalForm.ID], linkIndex: Int, in language: Language, cached: inout [PhonologicalForm.ID: Int]
    ) throws -> [Int] {
        try formIDs.enumerated().map { index, id in
            if let count = cached[id] { return count }
            guard let form = language.phonologicalForms[id] else {
                throw ValidationError(path: ["links", String(linkIndex), "spokenFormIDs", String(index)],
                                      reason: "unknown phonological form \(id)")
            }
            let count = form.syllables.reduce(0) { count, syllable in
                count + syllable.onset.count + syllable.nucleus.count + syllable.coda.count
            }
            cached[id] = count
            return count
        }
    }

    static func directAlignmentCoordinates(
        for link: Link, unitIndices: Range<Int>?
    ) throws -> (forms: [PhonologicalForm.ID], units: Range<Int>) {
        guard let formIDs = link.spokenFormIDs, !formIDs.isEmpty else {
            throw ValidationError(path: ["linkID"], reason: "alignment requires an explicit spoken form sequence")
        }
        guard let unitIndices else {
            throw ValidationError(path: ["linkID"], reason: "alignment requires an explicit written unit sequence")
        }
        return (formIDs, unitIndices)
    }

    static func validateResolvedAlignment(
        _ alignment: SpellingAlignment, unitIndices: Range<Int>, formIDs: [PhonologicalForm.ID], linkIndex: Int, in language: Language,
        ownsSpan: ((SpellingAlignment.SegmentSpan) -> Bool)? = nil
    ) throws {
        var cached: [PhonologicalForm.ID: Int] = [:]
        let counts = try alignmentSegmentCounts(for: formIDs, linkIndex: linkIndex, in: language, cached: &cached)
        try validateResolvedAlignment(alignment, unitIndices: unitIndices, segmentCounts: counts, ownsSpan: ownsSpan)
    }

    static func validateResolvedAlignment(
        _ alignment: SpellingAlignment, unitIndices: Range<Int>, segmentCounts: [Int],
        ownsSpan: ((SpellingAlignment.SegmentSpan) -> Bool)? = nil
    ) throws {
        var claimedUnits: Set<Int> = []
        var claimedSegments: [Int: Set<Int>] = [:]
        try alignment.groups.enumerated().forEach { index, group in
            let path = ["groups", String(index)]
            try Self.claimAlignmentUnits(group.unitPositions, in: unitIndices, at: path + ["unitPositions"], claimed: &claimedUnits)
            switch group.target {
            case let .segments(spans):
                try Self.claimAlignmentSpans(spans, linkID: alignment.linkID, counts: segmentCounts, at: path + ["target"],
                                             ownsSpan: ownsSpan, claimed: &claimedSegments)
            case .silent:
                break
            }
        }
    }

    func validateDirectAlignmentBinding(_ alignment: SpellingAlignment, in language: Language) throws {
        if alignment.languageID != languageID || language.id != languageID {
            throw ValidationError(path: ["languageID"], reason: "alignment, writing and speech must belong to the same variety")
        }
    }
}

private extension WritingDescription {
    static func claimAlignmentSpans(
        _ spans: [SpellingAlignment.SegmentSpan], linkID: String, counts: [Int], at path: [String],
        ownsSpan: ((SpellingAlignment.SegmentSpan) -> Bool)?, claimed: inout [Int: Set<Int>]
    ) throws {
        if spans.isEmpty {
            throw ValidationError(path: path, reason: "a spoken target requires at least one segment span")
        }
        try spans.enumerated().forEach { index, span in
            let field = path + ["spans", String(index)]
            if span.linkID != linkID {
                throw ValidationError(path: field + ["linkID"], reason: "segment span belongs to another speech link")
            }
            if !counts.indices.contains(span.formIndex) {
                throw ValidationError(path: field + ["formIndex"], reason: "spoken form position is outside the link")
            }
            let range = span.segments
            if range.isEmpty || range.lowerBound < 0 || range.upperBound > counts[span.formIndex] {
                throw ValidationError(path: field + ["segments"], reason: "segment range must be nonempty and within the spoken form")
            }
            if ownsSpan?(span) == false {
                throw ValidationError(path: field + ["segments"], reason: "segment range is outside the selected grammatical word")
            }
            if !range.allSatisfy({ claimed[span.formIndex, default: []].insert($0).inserted }) {
                throw ValidationError(path: field + ["segments"], reason: "underlying segment already belongs to an alignment span")
            }
        }
    }

    static func claimAlignmentUnits(
        _ positions: [Int], in indices: Range<Int>, at path: [String], claimed: inout Set<Int>
    ) throws {
        if positions.isEmpty {
            throw ValidationError(path: path, reason: "an alignment group requires at least one written position")
        }
        try positions.enumerated().forEach { index, position in
            let field = path + [String(index)]
            if !indices.contains(position) {
                throw ValidationError(path: field, reason: "position is outside the written unit sequence")
            }
            if !claimed.insert(position).inserted {
                throw ValidationError(path: field, reason: "written position already belongs to an alignment group")
            }
        }
    }
}
