import AppKit

enum Icon {
    /// The colon on its side with a crooked mouth.
    static func smirk(size: CGFloat = 18, color: NSColor = .black) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            let u = size / 18
            color.set()
            for x in [5.6, 12.4] {
                NSBezierPath(ovalIn: NSRect(x: (x - 1.8) * u, y: 9.9 * u, width: 3.6 * u, height: 3.6 * u)).fill()
            }
            let mouth = NSBezierPath()
            mouth.move(to: NSPoint(x: 4.6 * u, y: 4.9 * u))
            mouth.curve(to: NSPoint(x: 14.2 * u, y: 7.0 * u),
                        controlPoint1: NSPoint(x: 8.4 * u, y: 4.0 * u), controlPoint2: NSPoint(x: 12.4 * u, y: 4.0 * u))
            mouth.lineWidth = 1.9 * u
            mouth.lineCapStyle = .round
            mouth.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }

    static func app(size: CGFloat = 1024) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            let box = NSRect(x: size * 0.1, y: size * 0.1, width: size * 0.8, height: size * 0.8)
            NSColor(srgbRed: 1.0, green: 0.80, blue: 0.16, alpha: 1).setFill()
            NSBezierPath(roundedRect: box, xRadius: size * 0.18, yRadius: size * 0.18).fill()
            let face = smirk(size: size * 0.64, color: NSColor(srgbRed: 0.16, green: 0.11, blue: 0.05, alpha: 1))
            face.isTemplate = false
            face.draw(in: NSRect(x: size * 0.18, y: size * 0.18, width: size * 0.64, height: size * 0.64))
            return true
        }
    }
}
