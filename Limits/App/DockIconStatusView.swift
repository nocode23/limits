import AppKit

/// Procedurally redraws the app's own icon design — dark rounded backdrop,
/// ring, centered number — with the live percent and threshold color,
/// instead of overlaying a foreign badge on the static artwork (which
/// already depicts a ring, so a generic overlay just doubled up on it).
/// Proportions (ring radius/stroke, corner radius, font size) are matched
/// by eye against Resources/Assets.xcassets/AppIcon.appiconset's artwork.
final class DockIconStatusView: NSView {
    var state = MeterDisplayState(percent: nil) {
        didSet {
            guard state != oldValue else { return }
            needsDisplay = true
        }
    }

    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let percent = state.percent else {
            NSImage(named: NSImage.applicationIconName)?.draw(in: bounds)
            return
        }

        let side = min(bounds.width, bounds.height)
        NSColor(Theme.panelGraphite).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: side * 0.224, yRadius: side * 0.224).fill()

        let lineWidth = side * 0.086
        let radius = side * 0.288
        let center = NSPoint(x: bounds.midX, y: bounds.midY)

        let track = NSBezierPath()
        track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
        track.lineWidth = lineWidth
        track.stroke(color: NSColor.white.withAlphaComponent(0.12))

        let clampedPercent = min(max(percent, 0), 100)
        let sweep = 360 * CGFloat(clampedPercent) / 100
        let progress = NSBezierPath()
        progress.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - sweep, clockwise: true)
        progress.lineWidth = lineWidth
        progress.lineCapStyle = .round
        progress.stroke(color: NSColor(Theme.flagColor(for: clampedPercent)))

        let text = "\(percent)%"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: side * 0.16, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let textSize = text.size(withAttributes: attrs)
        let origin = NSPoint(x: bounds.midX - textSize.width / 2, y: bounds.midY - textSize.height / 2)
        text.draw(at: origin, withAttributes: attrs)
    }
}

private extension NSBezierPath {
    func stroke(color: NSColor) {
        color.setStroke()
        stroke()
    }
}
