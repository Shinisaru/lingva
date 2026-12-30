import Foundation

/// Reads the exact decimal value of a JSON payload token with an integer destination.
enum ConfigurationPayloadInteger {
    case integer
    case normalized(Int)
    case fraction
    case overflow
    case malformed
    case other

    static func parse(_ token: Data) -> Self {
        guard let first = token.first, startsNumber(first) else {
            return token.isEmpty ? .malformed : .other
        }
        let negative = first == 0x2D
        let unsigned = negative ? token.dropFirst() : token
        let whole = unsigned.prefix(while: isDigit)
        if whole.isEmpty || (whole.first == 0x30 && whole.count > 1) { return .malformed }
        let remainder = unsigned.dropFirst(whole.count)
        if remainder.isEmpty {
            return Int(String(decoding: token, as: UTF8.self)) == nil ? .overflow : .integer
        }

        let hasFraction = remainder.first == 0x2E
        let fraction = hasFraction ? remainder.dropFirst().prefix(while: isDigit) : Data()
        if hasFraction && fraction.isEmpty { return .malformed }
        let exponent = hasFraction ? remainder.dropFirst(fraction.count + 1) : remainder
        // A larger exponent cannot cancel the decimal point or the token's own trailing zeros.
        let exponentLimit = token.count < Int.max / 2 ? token.count + 32 : Int.max / 2
        guard let decimalExponent = exponentValue(exponent, limit: exponentLimit) else { return .malformed }

        var digits = Data(whole)
        digits.append(fraction)
        let significant = digits.drop(while: { $0 == 0x30 })
        if significant.isEmpty { return .normalized(0) }

        let (shift, scaleOverflow) = decimalExponent.subtractingReportingOverflow(fraction.count)
        if scaleOverflow || shift == Int.min { return .fraction }
        let highestDigitCount = String(Int.max).count
        if shift >= 0 {
            if shift > highestDigitCount || significant.count > highestDigitCount - shift { return .overflow }
            return normalized(sign: negative, digits: significant, zeros: shift)
        }

        let removed = -shift
        if removed >= significant.count || significant.suffix(removed).contains(where: { $0 != 0x30 }) { return .fraction }
        if significant.count - removed > highestDigitCount { return .overflow }
        return normalized(sign: negative, digits: significant.dropLast(removed), zeros: 0)
    }

    static func startsNumber(_ byte: UInt8) -> Bool {
        isDigit(byte) || byte == 0x2D || byte == 0x2B || byte == 0x2E
    }
}

private extension ConfigurationPayloadInteger {
    static func exponentValue(_ exponent: Data, limit: Int) -> Int? {
        guard let marker = exponent.first else { return 0 }
        if marker != 0x45 && marker != 0x65 { return nil }
        let signedDigits = exponent.dropFirst()
        let sign = signedDigits.first
        let digits = sign == 0x2B || sign == 0x2D ? signedDigits.dropFirst() : signedDigits
        if digits.isEmpty || !digits.allSatisfy(isDigit) { return nil }
        let magnitude = digits.reduce(0) { partial, byte in
            let digit = Int(byte - 0x30)
            return partial > (limit - digit) / 10 ? limit : partial * 10 + digit
        }
        return sign == 0x2D ? -magnitude : magnitude
    }

    static func isDigit(_ byte: UInt8) -> Bool {
        (0x30...0x39).contains(byte)
    }

    static func normalized(sign: Bool, digits: Data, zeros: Int) -> Self {
        let spelling = (sign ? "-" : "") + String(decoding: digits, as: UTF8.self) + String(repeating: "0", count: zeros)
        return Int(spelling).map(Self.normalized) ?? .overflow
    }
}
