import Foundation

public extension Phonology {
    /// Enumerates every licensed parse in a repeatable order. No parses means a known sequence
    /// cannot form a word. New syllables have unannotated stress.
    func syllabifications(of ids: [Phoneme.ID]) throws -> AnySequence<PhonologicalWord> {
        try syllabifications(of: ids, preference: .unranked)
    }
}

extension Phonology {
    func syllabifications(of ids: [Phoneme.ID], preference: SyllabificationPreference) throws -> AnySequence<PhonologicalWord> {
        if ids.isEmpty { throw EmptyPhonologicalWordError() }
        let segments = try ids.enumerated().map { index, id in
            guard let phoneme = phonemes[id] else { throw UnknownPhonemeInSequenceError(id: id, index: index) }
            return phoneme
        }
        let chart = SyllabificationChart(segments: segments, phonology: self)
        return AnySequence { ParseIterator(chart: chart, ids: ids, preference: preference) }
    }
}

/// An unknown inventory ID in an unsyllabified sequence, with its zero-based input index.
public struct UnknownPhonemeInSequenceError: Equatable, LocalizedError {
    public let id: Phoneme.ID
    public let index: Int

    public init(id: Phoneme.ID, index: Int) {
        self.id = id
        self.index = index
    }

    public var errorDescription: String? { "unknown phoneme `\(id)` at input index \(index)" }
}

private struct SyllabificationChart {
    // At each starting offset store the possible end offsets that lead to a complete word.
    let coda: [ArraySlice<Int>]
    let junctures: JunctureRestrictions?
    let nucleus: [ArraySlice<Int>]
    let onset: [ArraySlice<Int>]

    init(segments: [Phoneme], phonology: Phonology) {
        func spans(_ constituent: Syllable.Constituent) -> ConstituentSpans {
            guard let patterns = phonology.syllablePatterns[constituent] else {
                return .unrestricted(minimumLength: constituent == .nucleus ? 1 : 0)
            }
            return .declared((0...segments.count).map { start in
                let ends = patterns.compactMap { pattern -> Int? in
                    if pattern.count > segments.count - start { return nil }
                    let length = pattern.matchedPrefixLength(in: segments[start...], classes: phonology.phonemeClasses)
                    return length == pattern.count ? start + length : nil
                }
                // Identity, feature and class patterns may license the same span.
                return Set(ends).sorted()
            })
        }

        junctures = phonology.forbiddenJunctures.isEmpty ? nil : JunctureRestrictions(phonology: phonology, segments: segments)
        let codaSpans = spans(.coda)
        let nucleusSpans = spans(.nucleus)
        let onsetSpans = spans(.onset)
        var codaStarts = ViableOffsets(lastIndex: segments.count)
        var nucleusStarts = ViableOffsets(lastIndex: segments.count)
        var wordStarts = ViableOffsets(lastIndex: segments.count)
        wordStarts.insert(segments.count) // A coda may finish the word here.

        // A nucleus advances at least one segment. At a given offset we can therefore
        // resolve the nucleus first, then a possibly empty onset, then a possibly empty coda.
        (0...segments.count).reversed().forEach { index in
            if nucleusSpans.canReach(codaStarts, from: index) { nucleusStarts.insert(index) }
            if onsetSpans.canReach(nucleusStarts, from: index) { wordStarts.insert(index) }
            if codaSpans.canReach(wordStarts, from: index) { codaStarts.insert(index) }
        }
        coda = codaSpans.ends(reaching: wordStarts)
        nucleus = nucleusSpans.ends(reaching: codaStarts)
        onset = onsetSpans.ends(reaching: nucleusStarts)
    }

    /// An earlier legal split leaves more of the interval in the onset.
    func hasLongerOnset(
        afterNucleusEndingAt left: Int, boundary: Int, beforeNucleusAt right: Int, allows: (Int) -> Bool = { _ in true }
    ) -> Bool {
        let firstSplit = coda[left].first { split in
            split >= boundary || (onset[split].contains(right) && allows(split))
        }
        return firstSplit.map { $0 < boundary } ?? false
    }
}

private struct JunctureRestrictions {
    let phonology: Phonology
    let segments: [Phoneme]

    func allows(_ kind: ForbiddenJuncture.Kind, at offset: Int, initial: Bool, final: Bool) -> Bool {
        !phonology.forbids(kind, left: segments[offset - 1], right: segments[offset], initial: initial, final: final)
    }

    /// With the two nuclei fixed, moving their boundary changes only these three contacts.
    func allowsMedialSplit(coda: Int, boundary: Int, nucleus: Int, initial: Bool, final: Bool) -> Bool {
        let hasCoda = coda < boundary
        let hasOnset = boundary < nucleus
        return (!hasCoda || allows(.nucleusCoda, at: coda, initial: initial, final: false))
            && (!hasCoda || !hasOnset || allows(.codaOnset, at: boundary, initial: initial, final: final))
            && (!hasOnset || allows(.onsetNucleus, at: nucleus, initial: false, final: final))
    }
}

private enum ConstituentSpans {
    case declared([[Int]])
    case unrestricted(minimumLength: Int)

    func canReach(_ offsets: ViableOffsets, from start: Int) -> Bool {
        switch self {
        case let .declared(matches): matches[start].contains { offsets.included[$0] }
        case let .unrestricted(minimumLength): start + minimumLength <= offsets.largest
        }
    }

    func ends(reaching offsets: ViableOffsets) -> [ArraySlice<Int>] {
        switch self {
        case let .declared(matches):
            return matches.map { ends in ends.filter { offsets.included[$0] }[...] }
        case let .unrestricted(minimumLength):
            // All starts share slices of one buffer, including for completely open profiles.
            let ends = offsets.included.indices.filter { offsets.included[$0] }
            var lower = 0
            return offsets.included.indices.map { start in
                let earliest = start + minimumLength
                if lower < ends.count && ends[lower] < earliest { lower += 1 }
                return ends[lower...]
            }
        }
    }
}

private struct ParseIterator: IteratorProtocol {
    private struct Frame {
        let constituent: Syllable.Constituent
        let start: Int
        let suffix: Suffix?
        var ends: ArraySlice<Int>

        init(constituent: Syllable.Constituent, start: Int, ends: ArraySlice<Int>, suffix: Suffix? = nil) {
            self.constituent = constituent
            self.start = start
            self.suffix = suffix
            self.ends = ends
        }
    }

    private struct Suffix {
        let resultCount: Int
        let state: SuffixState
    }

    private struct SuffixState: Hashable {
        let onset: Int
        let previousCoda: Int
        let previousIsInitial: Bool
    }

    private let chart: SyllabificationChart
    private let ids: [Phoneme.ID]
    private let preference: SyllabificationPreference
    private var failedSuffixes: Set<SuffixState> = []
    private var resultCount = 0
    private var stack: [Frame]

    init(chart: SyllabificationChart, ids: [Phoneme.ID], preference: SyllabificationPreference) {
        self.chart = chart
        self.ids = ids
        self.preference = preference
        stack = [Frame(constituent: .onset, start: 0, ends: chart.onset[0])]
    }

    mutating func next() -> PhonologicalWord? {
        // Resume at the last unexplored boundary. Explicit frames bound stack use for long words.
        while var frame = stack.popLast() {
            guard let end = frame.ends.popFirst() else {
                if let suffix = frame.suffix, suffix.resultCount == resultCount {
                    failedSuffixes.insert(suffix.state)
                }
                continue
            }
            stack.append(frame)
            switch frame.constituent {
            case .onset:
                if chart.junctures == nil && preference == .maximalOnset && stack.count > 1 {
                    let previousCoda = stack[stack.count - 2]
                    if chart.hasLongerOnset(afterNucleusEndingAt: previousCoda.start, boundary: frame.start, beforeNucleusAt: end) { continue }
                }
                stack.append(Frame(constituent: .nucleus, start: end, ends: chart.nucleus[end]))
            case .nucleus:
                stack.append(Frame(constituent: .coda, start: end, ends: chart.coda[end]))
            case .coda:
                // The right syllable's word-final status becomes known when its coda ends.
                if let restrictions = chart.junctures, !allowsSyllable(endingAt: end, restrictions: restrictions) { continue }
                if end == ids.count {
                    resultCount += 1
                    return word
                }
                // Future contacts and onset ranking depend on the preceding coda's
                // span and word-initial status. A failed suffix can then be pruned
                // for every earlier parse that reaches the same boundary.
                let suffix = chart.junctures.map { _ in
                    SuffixState(onset: end, previousCoda: frame.start, previousIsInitial: stack.count == 3)
                }
                if let suffix, failedSuffixes.contains(suffix) { continue }
                stack.append(Frame(constituent: .onset, start: end, ends: chart.onset[end],
                                   suffix: suffix.map { Suffix(resultCount: resultCount, state: $0) }))
            }
        }
        return nil
    }

    private func allowsSyllable(endingAt end: Int, restrictions: JunctureRestrictions) -> Bool {
        let index = stack.count - 3
        let start = stack[index].start
        let nucleus = stack[index + 1].start
        let coda = stack[index + 2].start
        let final = end == ids.count
        if final && coda < end && !restrictions.allows(.nucleusCoda, at: coda, initial: index == 0, final: true) { return false }
        if index == 0 {
            return start == nucleus || restrictions.allows(.onsetNucleus, at: nucleus, initial: true, final: final)
        }

        let previousCoda = stack[index - 1].start
        func allows(_ boundary: Int) -> Bool {
            restrictions.allowsMedialSplit(coda: previousCoda, boundary: boundary, nucleus: nucleus, initial: index == 3, final: final)
        }
        if !allows(start) { return false }
        return preference == .unranked || !chart.hasLongerOnset(afterNucleusEndingAt: previousCoda, boundary: start,
                                                                beforeNucleusAt: nucleus, allows: allows)
    }

    private var word: PhonologicalWord {
        stride(from: 0, to: stack.count, by: 3).map { frame in
            let onset = stack[frame].start
            let nucleus = stack[frame + 1].start
            let coda = stack[frame + 2].start
            let end = frame + 3 < stack.count ? stack[frame + 3].start : ids.count
            return Syllable(
                coda: ids[coda..<end], firstNuclearPhoneme: ids[nucleus],
                remainingNucleus: ids[(nucleus + 1)..<coda], onset: ids[onset..<nucleus]
            )
        }
    }
}

private struct ViableOffsets {
    private(set) var included: [Bool]
    private(set) var largest = -1

    init(lastIndex: Int) {
        included = Array(repeating: false, count: lastIndex + 1)
    }

    mutating func insert(_ index: Int) {
        included[index] = true
        largest = max(largest, index)
    }
}
