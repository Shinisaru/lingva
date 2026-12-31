/// Exact allocation within one supplied sibling group.
struct SpeakerShares {
    struct Allocation: Equatable {
        let id: String
        let share: Fraction
    }

    struct Fraction: Equatable {
        let denominator: Int
        let numerator: Int

        init(_ numerator: Int, _ denominator: Int) {
            self.denominator = denominator
            self.numerator = numerator
        }
    }

    enum Request {
        case fixed(Fraction)
        case weighted(Int)
    }

    struct Sibling {
        let id: String
        let request: Request
    }

    /// Validates the whole group and returns reduced, positive shares in input order.
    static func allocate(_ siblings: [Sibling]) throws -> [Allocation] {
        if siblings.isEmpty {
            throw GenerationError(
                "emptySiblingGroup", operation: "allocateSpeakerShares", path: ["siblings"],
                reason: "There are no siblings to allocate speakers to.", action: "Supply at least one sibling."
            )
        }

        var ids = Set<String>()
        var totalWeight = Wide(0)
        let requests: [ValidatedRequest] = try siblings.enumerated().map { index, sibling in
            let path = ["siblings", String(index)]
            if !ids.insert(sibling.id).inserted {
                throw GenerationError(
                    "duplicateSibling", operation: "allocateSpeakerShares", ownerID: sibling.id, path: path + ["id"],
                    reason: "This ID already occurs in the sibling group.", action: "Use a unique ID for each sibling."
                )
            }
            switch sibling.request {
            case .fixed(let share):
                return .fixed(try validated(share, operation: "allocateSpeakerShares", id: sibling.id, path: path + ["share"]))
            case .weighted(let weight):
                if weight <= 0 {
                    throw GenerationError(
                        "invalidWeight", operation: "allocateSpeakerShares", ownerID: sibling.id, path: path + ["weight"],
                        reason: "A free sibling's weight must be positive.", action: "Supply a positive integer weight."
                    )
                }
                totalWeight = totalWeight.adding(UInt(weight))
                return .weighted(UInt(weight))
            }
        }

        let fixed: [(index: Int, share: Ratio)] = requests.enumerated().compactMap { index, request in
            switch request {
            case .fixed(let share): (index, share)
            case .weighted: nil
            }
        }
        let remaining = try remainder(after: fixed, in: siblings)
        if totalWeight == Wide(0), !remaining.numerator.words.isEmpty {
            throw GenerationError(
                "incompleteShares", operation: "allocateSpeakerShares", path: ["siblings"],
                reason: "All shares are fixed and they sum to less than one.",
                action: "Adjust the fixed shares to total one or give at least one sibling a weight."
            )
        }

        return try requests.enumerated().map { index, request in
            let id = siblings[index].id
            let path = ["siblings", String(index)]
            switch request {
            case .fixed(let share):
                return Allocation(id: id, share: Fraction(Int(share.numerator), Int(share.denominator)))
            case .weighted(let weight):
                if remaining.numerator.words.isEmpty {
                    throw GenerationError(
                        "noUnallocatedShare", operation: "allocateSpeakerShares", ownerID: id, path: path + ["weight"],
                        reason: "The fixed shares already sum to one.",
                        action: "Reduce the fixed shares to leave a positive remainder for weighted siblings."
                    )
                }
                let share = try remaining.scaled(
                    by: weight, over: totalWeight, limit: limit("allocateSpeakerShares", id: id, path: path + ["weight"])
                )
                return Allocation(id: id, share: share)
            }
        }
    }

    /// Converts the child's immediate share into a share of the parent's reference population.
    static func product(_ parent: Fraction, _ child: Fraction) throws -> Fraction {
        let left = try validated(parent, operation: "multiplySpeakerShares", id: nil, path: ["parentShare"])
        let right = try validated(child, operation: "multiplySpeakerShares", id: nil, path: ["childShare"])
        return try Remainder(left).scaled(
            by: right.numerator, over: Wide(right.denominator),
            limit: limit("multiplySpeakerShares", id: nil, path: ["childShare"])
        )
    }
}

private extension SpeakerShares {
    /// Little-endian words for fixed subtotals that exceed the input and result widths.
    struct Magnitude {
        let words: [UInt]

        init(_ value: UInt) {
            self.init(words: [value])
        }

        init(words: [UInt]) {
            var words = words
            while words.last == 0 {
                words.removeLast()
            }
            self.words = words
        }
    }

    struct Ratio {
        let denominator: UInt
        let numerator: UInt
    }

    struct Remainder {
        let denominator: Magnitude
        let numerator: Magnitude

        init(_ ratio: Ratio) {
            self.init(denominator: Magnitude(ratio.denominator), numerator: Magnitude(ratio.numerator))
        }

        init(denominator: Magnitude, numerator: Magnitude) {
            self.denominator = denominator
            self.numerator = numerator
        }
    }

    enum ValidatedRequest {
        case fixed(Ratio)
        case weighted(UInt)
    }

    /// Two machine words suffice for one product or the sum of an array of positive Int weights.
    struct Wide: Equatable {
        let high: UInt
        let low: UInt

        init(_ low: UInt, high: UInt = 0) {
            self.high = high
            self.low = low
        }
    }

    static func gcd(_ first: UInt, _ second: UInt) -> UInt {
        var a = first
        var b = second
        while b != 0 {
            (a, b) = (b, a % b)
        }
        return a
    }

    static func limit(_ operation: String, id: String?, path: [String]) -> GenerationError {
        GenerationError(
            "speakerShareLimit", operation: operation, ownerID: id, path: path,
            reason: "The reduced share needs a denominator larger than Int.max.",
            action: "Use simpler shares or change the weight ratios so the exact denominator fits."
        )
    }

    static func remainder(after fixed: [(index: Int, share: Ratio)], in siblings: [Sibling]) throws -> Remainder {
        // Process equal denominators consecutively and report the input position for an excess.
        let ordered = fixed.sorted {
            ($0.share.denominator, $0.share.numerator) < ($1.share.denominator, $1.share.numerator)
        }
        return try ordered.reduce(Remainder(Ratio(denominator: 1, numerator: 1))) { remaining, fixed in
            let id = siblings[fixed.index].id
            let path = ["siblings", String(fixed.index), "share"]
            return try remaining.subtracting(
                fixed.share,
                excess: GenerationError(
                    "excessFixedShares", operation: "allocateSpeakerShares", ownerID: id, path: path,
                    reason: "The fixed shares sum to more than one.", action: "Reduce one or more fixed shares."
                )
            )
        }
    }

    static func validated(_ share: Fraction, operation: String, id: String?, path: [String]) throws -> Ratio {
        let field: String?
        if share.denominator <= 0 {
            field = "denominator"
        } else if share.numerator <= 0 || share.numerator > share.denominator {
            field = "numerator"
        } else {
            field = nil
        }
        if let field {
            throw GenerationError(
                "invalidShare", operation: operation, ownerID: id, path: path + [field],
                reason: "A share requires positive components and must be at most one.",
                action: "Supply a positive fraction no greater than one."
            )
        }
        let factor = gcd(UInt(share.numerator), UInt(share.denominator))
        return Ratio(denominator: UInt(share.denominator) / factor, numerator: UInt(share.numerator) / factor)
    }
}

private extension SpeakerShares.Magnitude {
    func dividing(by divisor: UInt) -> (quotient: Self, remainder: UInt) {
        var remainder: UInt = 0
        let quotient = words.reversed().map { word in
            let part = divisor.dividingFullWidth((high: remainder, low: word))
            remainder = part.remainder
            return part.quotient
        }
        return (Self(words: quotient.reversed()), remainder)
    }

    func multiplied(by factor: UInt) -> Self {
        var carry: UInt = 0
        let product = words.map { word in
            let part = word.multipliedFullWidth(by: factor)
            let sum = part.low.addingReportingOverflow(carry)
            carry = part.high + (sum.overflow ? 1 : 0)
            return sum.partialValue
        }
        return Self(words: product + [carry])
    }

    func subtracting(_ other: Self) -> Self? {
        if words.count < other.words.count {
            return nil
        }
        var borrow = false
        let difference = words.enumerated().map { index, word in
            let part = word.subtractingReportingOverflow(index < other.words.count ? other.words[index] : 0)
            let adjusted = part.partialValue.subtractingReportingOverflow(borrow ? 1 : 0)
            borrow = part.overflow || adjusted.overflow
            return adjusted.partialValue
        }
        return borrow ? nil : Self(words: difference)
    }

    var wide: SpeakerShares.Wide? {
        switch words.count {
        case 0: SpeakerShares.Wide(0)
        case 1: SpeakerShares.Wide(words[0])
        case 2: SpeakerShares.Wide(words[0], high: words[1])
        default: nil
        }
    }
}

private extension SpeakerShares.Remainder {
    func scaled(
        by numerator: UInt,
        over denominator: SpeakerShares.Wide,
        limit: @autoclosure () -> GenerationError
    ) throws -> SpeakerShares.Fraction {
        let common = SpeakerShares.gcd(denominator.dividing(by: numerator).remainder, numerator)
        let weight = numerator / common
        let total = denominator.dividing(by: common).quotient
        let cancelDenominator = SpeakerShares.gcd(self.denominator.dividing(by: weight).remainder, weight)
        guard let reducedDenominator = self.denominator.dividing(by: cancelDenominator).quotient.wide,
              reducedDenominator.high == 0, reducedDenominator.low <= UInt(Int.max),
              let remainingNumerator = self.numerator.wide else {
            throw limit()
        }
        // With the reduced denominator in range, both original components fit two words.
        let cancelNumerator = total.gcd(with: remainingNumerator)
        let reducedTotal = total.dividing(by: cancelNumerator).quotient
        let reducedNumerator = remainingNumerator.dividing(by: cancelNumerator).quotient
        let top = reducedNumerator.low.multipliedReportingOverflow(by: weight / cancelDenominator)
        let bottom = reducedDenominator.low.multipliedReportingOverflow(by: reducedTotal.low)
        guard reducedTotal.high == 0, reducedNumerator.high == 0, !top.overflow, !bottom.overflow,
              let resultNumerator = Int(exactly: top.partialValue), let resultDenominator = Int(exactly: bottom.partialValue) else {
            throw limit()
        }
        return SpeakerShares.Fraction(resultNumerator, resultDenominator)
    }

    func subtracting(
        _ other: SpeakerShares.Ratio,
        excess: @autoclosure () -> GenerationError
    ) throws -> Self {
        let shared = SpeakerShares.gcd(denominator.dividing(by: other.denominator).remainder, other.denominator)
        let reducedDenominator = denominator.dividing(by: shared).quotient
        let left = numerator.multiplied(by: other.denominator / shared)
        let right = reducedDenominator.multiplied(by: other.numerator)
        guard let difference = left.subtracting(right) else {
            throw excess()
        }
        if difference.words.isEmpty {
            return Self(denominator: SpeakerShares.Magnitude(1), numerator: difference)
        }
        // With reduced operands any factor still shared by the difference and denominator divides shared.
        let cancel = SpeakerShares.gcd(difference.dividing(by: shared).remainder, shared)
        return Self(
            denominator: reducedDenominator.multiplied(by: other.denominator / cancel),
            numerator: difference.dividing(by: cancel).quotient
        )
    }
}

private extension SpeakerShares.Wide {
    func adding(_ value: UInt) -> Self {
        let sum = low.addingReportingOverflow(value)
        return Self(sum.partialValue, high: high + (sum.overflow ? 1 : 0))
    }

    func dividing(by divisor: UInt) -> (quotient: Self, remainder: UInt) {
        let part = divisor.dividingFullWidth((high: high % divisor, low: low))
        return (Self(part.quotient, high: high / divisor), part.remainder)
    }

    func dividing(by divisor: Self) -> (quotient: Self, remainder: Self) {
        if divisor.high == 0 {
            let part = dividing(by: divisor.low)
            return (part.quotient, Self(part.remainder))
        }
        let shift = divisor.high.leadingZeroBitCount - high.leadingZeroBitCount
        if shift < 0 {
            return (Self(0), self)
        }
        let carry = shift == 0 ? 0 : divisor.low >> (UInt.bitWidth - shift)
        var aligned = Self(divisor.low << shift, high: (divisor.high << shift) | carry)
        var quotient: UInt = 0
        var remainder = self
        stride(from: shift, through: 0, by: -1).forEach { bit in
            if let next = remainder.subtracting(aligned) {
                remainder = next
                quotient |= UInt(1) << bit
            }
            aligned = Self((aligned.low >> 1) | (aligned.high << (UInt.bitWidth - 1)), high: aligned.high >> 1)
        }
        return (Self(quotient), remainder)
    }

    func gcd(with other: Self) -> Self {
        var a = self
        var b = other
        while b != Self(0) {
            (a, b) = (b, a.dividing(by: b).remainder)
        }
        return a
    }

    func subtracting(_ other: Self) -> Self? {
        if (high, low) < (other.high, other.low) {
            return nil
        }
        let difference = low.subtractingReportingOverflow(other.low)
        return Self(difference.partialValue, high: high - other.high - (difference.overflow ? 1 : 0))
    }
}
