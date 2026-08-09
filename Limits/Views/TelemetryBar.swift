import SwiftUI

/// Segmented, glowing progress bar in the style of an F1 steering-wheel
/// telemetry readout — the signature visual element of the app.
struct TelemetryBar: View {
    let percent: Int
    private let segmentCount = 20

    var body: some View {
        let filled = filledSegments
        let color = Theme.flagColor(for: percent)
        HStack(spacing: 3) {
            ForEach(0..<segmentCount, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1)
                    .fill(index < filled ? color : Theme.hairline)
                    .shadow(color: index < filled ? color.opacity(0.7) : .clear, radius: 3)
            }
        }
        .frame(height: 10)
        .animation(.easeOut(duration: 0.4), value: percent)
    }

    private var filledSegments: Int {
        Int((Double(percent) / 100.0 * Double(segmentCount)).rounded())
    }
}
