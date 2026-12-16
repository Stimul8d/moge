import AppKit
import MogeCore
import SwiftUI

/// `Moge --snapshot DIR` draws the icon and the pop-up to files. The build uses the icon.
@MainActor
enum Snapshot {
    static func write(to dir: URL) {
        save(Icon.app(), pixels: 1024, to: dir.appendingPathComponent("icon.png"))
        save(Icon.smirk(size: 180), pixels: 180, to: dir.appendingPathComponent("menubar.png"))
        saveGrid(to: dir.appendingPathComponent("popup-gifs.png"))
        guard let index = EmojiIndex.bundled() else { return }
        for (query, scheme) in [("ta", ColorScheme.light), ("heart", .dark)] {
            let model = PopupModel()
            model.matches = index.search(query)
            let view = PopupView(model: model)
                .background(scheme == .dark ? Color(white: 0.16) : Color(white: 0.96))
                .clipShape(RoundedRectangle(cornerRadius: 11))
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            if let cg = renderer.cgImage {
                try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?
                    .write(to: dir.appendingPathComponent("popup-\(query).png"))
            }
        }
    }

    private static func saveGrid(to url: URL) {
        let model = PopupModel()
        let shapes: [(Double, Double)] = [(200, 112), (200, 200), (200, 300), (200, 150), (200, 90)]
        let gifs = shapes.enumerated().map { i, s in
            Gif(id: "\(i)", title: "", thumb: url, full: url, ratio: s.0 / s.1)
        }
        for (i, s) in shapes.enumerated() {
            model.thumbs["\(i)"] = NSImage(size: NSSize(width: s.0, height: s.1), flipped: false) { r in
                NSColor(hue: Double(i) / 5, saturation: 0.5, brightness: 0.9, alpha: 1).setFill()
                r.fill()
                NSColor.white.setFill()
                NSBezierPath(ovalIn: NSRect(x: r.midX - 30, y: r.midY - 30, width: 60, height: 60)).fill()
                return true
            }
        }
        model.gifs = .results(gifs)
        model.selected = 1
        let host = NSHostingView(rootView: PopupView(model: model).background(Color(white: 0.96)))
        host.frame = NSRect(origin: .zero, size: PopupView.size(model))
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }

    private static func save(_ image: NSImage, pixels: Int, to url: URL) {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}

extension EmojiIndex {
    static func bundled() -> EmojiIndex? {
        Bundle.main.url(forResource: "emoji", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? EmojiIndex(data: $0) }
    }
}
