import AppKit
import MogeCore
import SwiftUI

enum GifState: Equatable {
    case message(String)
    case results([Gif])
}

@MainActor
final class PopupModel: ObservableObject {
    /// When this is set, the pop-up shows GIFs and not emoji.
    @Published var gifs: GifState?
    @Published var thumbs: [String: NSImage] = [:]
    @Published var matches: [Match] = []
    @Published var selected = 0
    @Published var tone = 0
    var onPick: ((Int) -> Void)?
}

struct PopupView: View {
    @ObservedObject var model: PopupModel

    static func size(_ model: PopupModel) -> NSSize {
        switch model.gifs {
        case .results(let gifs): GifGrid.size(count: gifs.count)
        case .message: NSSize(width: GifGrid.width, height: 40)
        case nil: NSSize(width: EmojiList.width, height: EmojiList.height(rows: model.matches.count))
        }
    }

    var body: some View {
        switch model.gifs {
        case .results(let gifs): GifGrid(model: model, gifs: gifs)
        case .message(let text):
            Text(text).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
                .frame(width: GifGrid.width, height: 40)
        case nil: EmojiList(model: model)
        }
    }
}

struct GifGrid: View {
    static let columns = 3
    static let cell = CGSize(width: 116, height: 88)
    static let gap: CGFloat = 5
    static let padding: CGFloat = 7
    static let footer: CGFloat = 20
    static let width = CGFloat(columns) * cell.width + CGFloat(columns - 1) * gap + padding * 2

    static func size(count: Int) -> NSSize {
        let rows = CGFloat((count + columns - 1) / columns)
        return NSSize(width: width, height: rows * cell.height + (rows - 1) * gap + padding * 2 + footer)
    }

    @ObservedObject var model: PopupModel
    let gifs: [Gif]

    var body: some View {
        VStack(spacing: 0) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(Self.cell.width), spacing: Self.gap), count: Self.columns),
                      alignment: .leading, spacing: Self.gap) {
                ForEach(Array(gifs.enumerated()), id: \.element.id) { i, gif in
                    ZStack {
                        Color.primary.opacity(0.08)
                        if let image = model.thumbs[gif.id] {
                            MovingImage(image: image)
                                .aspectRatio(gif.ratio, contentMode: .fill)
                                .frame(width: Self.cell.width, height: Self.cell.height)
                        }
                    }
                    .frame(width: Self.cell.width, height: Self.cell.height)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(i == model.selected ? Color.accentColor : .clear, lineWidth: 3))
                    .contentShape(Rectangle())
                    .onTapGesture { model.onPick?(i) }
                    .accessibilityLabel(gif.title)
                }
            }
            Text("Powered by KLIPY").font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .frame(height: Self.footer, alignment: .bottom)
        }
        .padding(Self.padding)
        .frame(width: Self.width)
    }
}

/// SwiftUI's own image shows only the first frame of a GIF.
private struct MovingImage: NSViewRepresentable {
    let image: NSImage

    func makeNSView(context: Context) -> NSImageView {
        let view = NSImageView()
        view.imageScaling = .scaleAxesIndependently
        view.animates = true
        for axis in [NSLayoutConstraint.Orientation.horizontal, .vertical] {
            view.setContentCompressionResistancePriority(.init(1), for: axis)
            view.setContentHuggingPriority(.init(1), for: axis)
        }
        return view
    }

    func updateNSView(_ view: NSImageView, context: Context) {
        if view.image !== image { view.image = image }
    }
}

struct EmojiList: View {
    static let width: CGFloat = 260
    static let rowHeight: CGFloat = 30
    static let padding: CGFloat = 5

    @ObservedObject var model: PopupModel

    static func height(rows: Int) -> CGFloat { CGFloat(rows) * rowHeight + padding * 2 }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(model.matches.enumerated()), id: \.offset) { i, match in
                let on = i == model.selected
                HStack(spacing: 9) {
                    Text(match.emoji.character(tone: model.tone)).font(.system(size: 18)).frame(width: 26)
                    Text(":\(match.name):")
                        .font(.system(size: 13, weight: on ? .medium : .regular))
                        .foregroundStyle(on ? Color.white : Color.primary)
                        .lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 7)
                .frame(height: Self.rowHeight)
                .background(RoundedRectangle(cornerRadius: 7).fill(on ? Color.accentColor : .clear))
                .contentShape(Rectangle())
                .onTapGesture { model.onPick?(i) }
            }
        }
        .padding(Self.padding)
        .frame(width: Self.width)
    }
}

/// SwiftUI drops the first click on a window that is not key, and this window never is.
private final class FirstClickHostingView<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class Popup {
    let model = PopupModel()
    private let panel: NSPanel

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        let blur = NSVisualEffectView()
        blur.material = .menu
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = 11
        blur.layer?.masksToBounds = true
        let host = FirstClickHostingView(rootView: PopupView(model: model))
        host.autoresizingMask = [.width, .height]
        blur.addSubview(host)
        panel.contentView = blur
    }

    var isShown: Bool { panel.isVisible }

    func contains(_ point: NSPoint) -> Bool { panel.isVisible && panel.frame.contains(point) }

    func show(at caret: NSRect) {
        let size = PopupView.size(model)
        let area = (NSScreen.screens.first { $0.frame.intersects(caret) } ?? NSScreen.main)?.visibleFrame ?? .zero
        var origin = NSPoint(x: caret.minX - 12, y: caret.maxY + 6)
        if origin.y + size.height > area.maxY { origin.y = caret.minY - 6 - size.height }
        origin.x = min(max(origin.x, area.minX + 4), area.maxX - size.width - 4)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
        panel.invalidateShadow()
    }

    func hide() { panel.orderOut(nil) }
}
