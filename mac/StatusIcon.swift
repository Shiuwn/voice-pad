import AppKit

enum StatusIcon {
    static func image(paused: Bool) -> NSImage {
        let icon = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            let lines = NSBezierPath()
            lines.lineCapStyle = .round
            lines.lineJoinStyle = .round
            lines.lineWidth = 1.8
            func bar(_ x: CGFloat, _ bottom: CGFloat, _ top: CGFloat) {
                lines.move(to: NSPoint(x: x, y: bottom))
                lines.line(to: NSPoint(x: x, y: top))
            }
            bar(1.5, 7.5, 10.5)
            bar(5, 5, 13)
            bar(8.5, 2, 16)
            if paused {
                bar(14, 4, 14)
                bar(18, 4, 14)
            } else {
                bar(12, 5.5, 9)
                bar(16, 4, 14)
                lines.move(to: NSPoint(x: 13, y: 11.5))
                lines.line(to: NSPoint(x: 16, y: 14.5))
                lines.line(to: NSPoint(x: 19, y: 11.5))
            }
            lines.stroke()
            return true
        }
        icon.isTemplate = true
        return icon
    }
}
