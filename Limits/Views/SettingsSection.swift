import SwiftUI

/// Card-style section used throughout Settings — a graphite panel with a
/// red placard title, matching the rest of the app instead of native Form
/// grouping.
struct SettingsSection<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .placardStyle(size: 10, color: Theme.racingRedText)
            content
        }
        .padding(14)
        .background(Theme.panelGraphite)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.hairline, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
