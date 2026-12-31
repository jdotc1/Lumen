import Foundation

/// Reads a typed number as the person's region writes it, for every field that takes one.
///
/// All of the text must read as one number: "1,000" is a thousand where the comma groups digits and
/// one where it marks the fraction, and "1,5" is nothing at all where the comma groups. Text that
/// doesn't read whole is refused rather than guessed at, so a field keeps the value it had.
enum LumenNumberText {
    static func double(_ text: String, locale: Locale = .current) -> Double? {
        plain(text, locale: locale).flatMap(Double.init)
    }

    /// `text` in plain ASCII ("-1234.5", "1e300"), without grouping, or `nil` when it isn't a number.
    static func plain(_ text: String, locale: Locale = .current) -> String? {
        // Some regions wrap a minus sign in invisible direction marks.
        let marks: Set<Unicode.Scalar> = ["\u{200E}", "\u{200F}", "\u{061C}"]
        var rest = String(String.UnicodeScalarView(text.unicodeScalars.filter { !marks.contains($0) }))
            .trimmingCharacters(in: .whitespacesAndNewlines)[...]

        var sign = ""
        if let first = rest.first, "+-\u{2212}".contains(first) {
            sign = first == "+" ? "" : "-"
            rest = rest.dropFirst()
        }

        var exponent = ""
        if let mark = rest.firstIndex(where: { $0 == "e" || $0 == "E" }) {
            var power = rest[rest.index(after: mark)...]
            var powerSign = ""
            if let first = power.first, "+-\u{2212}".contains(first) {
                powerSign = first == "+" ? "" : "-"
                power = power.dropFirst()
            }
            guard let powerDigits = digits(power), !powerDigits.isEmpty else { return nil }
            exponent = "e" + powerSign + powerDigits
            rest = rest[..<mark]
        }

        let decimal = locale.decimalSeparator?.first ?? "."
        let parts = rest.split(separator: decimal, omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count),
              let whole = ungrouped(parts[0], separator: locale.groupingSeparator?.first),
              let fraction = parts.count == 2 ? digits(parts[1]) : "",
              !(whole.isEmpty && fraction.isEmpty) else { return nil }
        return sign + (whole.isEmpty ? "0" : whole) + (fraction.isEmpty ? "" : "." + fraction) + exponent
    }

    /// The digits of a whole part. Grouping has to sit where digits are grouped: three before the
    /// fraction, and two or three (as in 10,00,000) before that.
    private static func ungrouped(_ text: Substring, separator: Character?) -> String? {
        guard let separator else { return digits(text) }
        let groups = text.split(omittingEmptySubsequences: false) { isSeparator($0, for: separator) }
        guard groups.count > 1 else { return digits(text) }
        for (index, group) in groups.enumerated() {
            let sizes = index == groups.count - 1 ? 3...3 : index == 0 ? 1...3 : 2...3
            guard sizes.contains(group.count) else { return nil }
        }
        return digits(groups.joined()[...])
    }

    /// `text` without the grouping `shown` drew, where that's all that keeps it from reading as a number.
    ///
    /// Deleting a digit from "10,000" leaves "10,00". That comma is the field's own, not something the
    /// person wrote, so it says nothing about the number wherever it ends up. One they typed still counts.
    static func withoutOwnGrouping(_ text: String, shown: String, locale: Locale = .current) -> String {
        guard plain(text, locale: locale) == nil, let separator = locale.groupingSeparator?.first else { return text }
        let typed = Array(text), before = Array(shown)
        let start = zip(typed, before).prefix { $0 == $1 }.count
        let end = min(zip(typed.reversed(), before.reversed()).prefix { $0 == $1 }.count,
                      min(typed.count, before.count) - start)
        let kept = typed.enumerated().filter { index, character in
            let isOwn = index < start || index >= typed.count - end
            return !(isOwn && isSeparator(character, for: separator))
        }
        return String(kept.map(\.element))
    }

    /// Whether `character` stands for the region's separator. Regions that group with a narrow or
    /// no-break space, or a curly apostrophe, are typed with the plain key.
    private static func isSeparator(_ character: Character, for separator: Character) -> Bool {
        if character == separator { return true }
        if separator.isWhitespace { return character.isWhitespace }
        return "'\u{2019}".contains(separator) && "'\u{2019}".contains(character)
    }

    /// `text` in ASCII digits, or `nil` when anything in it isn't a digit.
    private static func digits(_ text: Substring) -> String? {
        var result = ""
        for character in text {
            guard character.unicodeScalars.count == 1,
                  character.unicodeScalars.first?.properties.numericType == .decimal,
                  let value = character.wholeNumberValue else { return nil }
            result += String(value)
        }
        return result
    }
}
