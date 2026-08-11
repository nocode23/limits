import SwiftUI

/// Flat pill switch matching the instrument-panel theme — replaces the
/// native macOS switch, which is backed by NSSwitch and dims automatically
/// whenever the window isn't key (e.g. clicking outside the popover),
/// unlike every other control in this UI, which is fully custom-drawn and
/// stays lit regardless of window focus.
struct TelemetryToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack {
                configuration.label
                Spacer(minLength: 12)
                Capsule()
                    .fill(configuration.isOn ? Theme.accent : Theme.carbonBlack)
                    .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                    .frame(width: 46, height: 26)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? Theme.carbonBlack : Theme.textSecondary)
                            .frame(width: 20, height: 20)
                            .padding(3)
                    }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

extension ToggleStyle where Self == TelemetryToggleStyle {
    static var telemetry: TelemetryToggleStyle { TelemetryToggleStyle() }
}
