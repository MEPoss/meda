import MedaCore
import Foundation

enum DayText {
    private static func style(_ base: Date.FormatStyle) -> Date.FormatStyle {
        var result = base.locale(Locale(identifier: "it_IT"))
        result.timeZone = MetadataDate.utc
        return result
    }

    static func short(_ day: Date?) -> String {
        day?.formatted(style(.dateTime.day().month(.abbreviated).year())) ?? "Senza data"
    }

    static func long(_ day: Date?) -> String {
        guard let text = day?.formatted(style(.dateTime.weekday(.wide).day().month(.wide).year())) else { return "Senza data" }
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    static func time(_ date: Date?) -> String {
        date?.formatted(style(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))) ?? "Senza ora"
    }
}
