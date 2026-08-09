import SwiftUI

/// Flat, bordered button matching the instrument-panel theme — no default
/// macOS bezel.
struct TelemetryButtonStyle: ButtonStyle {
    var isDestructive: Bool = false
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        let tint = isDestructive ? Theme.racingRedText : Theme.textPrimary
        configuration.label
            .font(Theme.placardFont(size: compact ? 9 : 11))
            .tracking(compact ? 0.6 : 1.4)
            .foregroundStyle(tint)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, compact ? 8 : 14)
            .padding(.vertical, compact ? 5 : 7)
            .background(
                RoundedRectangle(cornerRadius: 3)
                    .stroke(isDestructive ? Theme.racingRed.opacity(0.6) : Theme.hairline, lineWidth: 1)
            )
            .background(
                RoundedRectangle(cornerRadius: 3)
                    .fill(configuration.isPressed ? Theme.hairline.opacity(0.4) : .clear)
            )
    }
}

extension ButtonStyle where Self == TelemetryButtonStyle {
    static var telemetry: TelemetryButtonStyle { TelemetryButtonStyle() }
    static var telemetryDestructive: TelemetryButtonStyle { TelemetryButtonStyle(isDestructive: true) }
    static var telemetryCompact: TelemetryButtonStyle { TelemetryButtonStyle(compact: true) }
    static var telemetryCompactDestructive: TelemetryButtonStyle { TelemetryButtonStyle(isDestructive: true, compact: true) }
}
