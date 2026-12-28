import Foundation

public enum MetadataDate {
    public static let utc = TimeZone(identifier: "UTC")!

    private static func formatter(_ format: String) -> DateFormatter {
        let result = DateFormatter()
        result.locale = Locale(identifier: "en_US_POSIX")
        result.timeZone = utc
        result.dateFormat = format
        result.isLenient = false
        return result
    }

    /// Divide "2026:05:16 07:42:10.25+02:00" in data e coda (frazioni e fuso), così la coda si conserva.
    public static func parse(_ text: String) -> (date: Date, suffix: String)? {
        guard let date = formatter("yyyy:MM:dd HH:mm:ss").date(from: String(text.prefix(19))) else { return nil }
        return (date, String(text.dropFirst(19)))
    }

    private static func zoned(_ zone: TimeZone) -> DateFormatter {
        let result = formatter("yyyy:MM:dd HH:mm:ssxxx")
        result.timeZone = zone
        return result
    }

    /// Data con il fuso: quello già nel file, altrimenti quello del Mac in quel giorno.
    static func zoned(_ date: Date, suffix: String) -> String {
        if suffix.contains(/([+-]\d{2}:\d{2}|Z)$/) { return exif(date) + suffix }
        let instant = date.addingTimeInterval(-Double(TimeZone.current.secondsFromGMT(for: date)))
        return local(date.addingTimeInterval(-Double(TimeZone.current.secondsFromGMT(for: instant))))
    }

    /// Per le date del file, che sono istanti precisi.
    static func local(_ date: Date) -> String { zoned(.current).string(from: date) }
    static func instant(_ text: String) -> Date? { zoned(.current).date(from: text) }

    public static func exif(_ date: Date) -> String { formatter("yyyy:MM:dd HH:mm:ss").string(from: date) }
    public static func display(_ date: Date) -> String { formatter("dd/MM/yyyy HH:mm:ss").string(from: date) }
}
