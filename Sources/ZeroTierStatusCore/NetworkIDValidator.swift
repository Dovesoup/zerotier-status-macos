import Foundation

public enum NetworkIDValidator {
    private static let asciiZero = UInt8(ascii: "0")
    private static let asciiNine = UInt8(ascii: "9")
    private static let asciiLowercaseA = UInt8(ascii: "a")
    private static let asciiLowercaseF = UInt8(ascii: "f")

    public static func normalize(_ value: String) -> String? {
        let normalized = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let bytes = normalized.utf8

        guard bytes.count == 16, bytes.allSatisfy(isASCIIHexDigit) else {
            return nil
        }

        return normalized
    }

    private static func isASCIIHexDigit(_ byte: UInt8) -> Bool {
        (asciiZero...asciiNine).contains(byte)
            || (asciiLowercaseA...asciiLowercaseF).contains(byte)
    }
}
