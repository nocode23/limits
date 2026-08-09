import Foundation

enum Formatters {
    /// "8. 8. 16:36" — compact date + time for window start/end.
    static let clockRange: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("d. M. HH:mm")
        return formatter
    }()
}
