import Foundation

enum Formatters {
    private static let englishLocale = Locale(identifier: "en_US")

    /// "8/9 16:36" — compact date + time for window start/end.
    static let clockRange: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = englishLocale
        formatter.setLocalizedDateFormatFromTemplate("M/d HH:mm")
        return formatter
    }()

    /// "2 minutes ago" — always English, regardless of the system language.
    /// Unlike `DateFormatter`, `RelativeDateTimeFormatter` isn't Sendable;
    /// it's only ever touched from MainActor SwiftUI view code.
    nonisolated(unsafe) static let relative: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = englishLocale
        return formatter
    }()
}
