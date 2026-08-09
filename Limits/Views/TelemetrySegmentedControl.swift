import SwiftUI

/// Flat, full-width segmented selector matching the instrument-panel theme —
/// replaces the native macOS segmented Picker, which doesn't take dark
/// custom styling and sized inconsistently with the rest of the window.
struct TelemetrySegmentedControl<T: Hashable>: View {
    let options: [(label: String, value: T)]
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.value) { option in
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(Theme.placardFont(size: 10))
                        .tracking(1)
                        .foregroundStyle(option.value == selection ? Theme.carbonBlack : Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(option.value == selection ? Theme.racingRed : Theme.carbonBlack)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option.value == selection ? .isSelected : [])
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.hairline, lineWidth: 1))
    }
}
