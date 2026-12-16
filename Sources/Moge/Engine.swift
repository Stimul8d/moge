import AppKit
import MogeCore

/// Joins the key watcher, the search and the pop-up.
@MainActor
final class Engine {
    private let index: EmojiIndex
    private let tap = KeyTap()
    private let popup = Popup()
    private var code = Shortcode()
    private var matches: [Match] = []
    private var selected = 0
    private var caret: NSRect?
    /// Goes up with each new shortcode, so a late caret answer cannot open an old pop-up.
    private var session = 0
    private var search: Task<Void, Never>?
    /// The app being typed in. The screenshot tool can take the focus and give it back.
    private var typingApp: pid_t?
    /// Answers since Moge opened, so the same words never use a second search.
    private var found: [String: [Gif]] = [:]

    init(index: EmojiIndex) {
        self.index = index
        popup.model.onPick = { [weak self] i in self?.accept(i) }
    }

    func start() -> Bool {
        tap.onEvent = { [weak self] type, event in
            MainActor.assumeIsolated { self?.handle(type, event) ?? false }
        }
        guard tap.start() else { return false }
        typingApp = NSWorkspace.shared.frontmostApplication?.processIdentifier
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let pid = app?.processIdentifier
            let isScreenshot = app?.bundleIdentifier == Screenshot.bundleID
            MainActor.assumeIsolated {
                guard let self, !isScreenshot, pid != self.typingApp else { return }
                self.typingApp = pid
                self.reset()
            }
        }
        return true
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        guard type == .keyDown else {
            let keep = popup.isShown && (popup.contains(NSEvent.mouseLocation) || Screenshot.covers(event.location))
            if !keep { reset() }
            return false
        }
        if Screenshot.isShortcut(event) { return false }
        guard Settings.isOn(in: NSWorkspace.shared.frontmostApplication?.bundleIdentifier) else {
            reset()
            return false
        }
        if !event.flags.isDisjoint(with: [.maskCommand, .maskControl]) {
            reset()
            return false
        }

        let key = event.getIntegerValueField(.keyboardEventKeycode)
        if let words = code.gifWords, let held = handleGifKey(key, words) { return held }
        if !matches.isEmpty {
            switch key {
            case 36, 76, 48: accept(selected); return true
            case 53: reset(); return true
            case 125: move(1); return true
            case 126: move(-1); return true
            default: break
            }
        }

        switch key {
        case 51:
            // Option with Delete removes a whole word.
            apply(code.handle(event.flags.contains(.maskAlternate) ? .reset : .backspace))
        case 36, 76, 48, 53, 115...117, 119, 121, 123...126:
            reset()
        default:
            let text = event.typedText
            guard !text.isEmpty else { return false }
            let change = code.handle(.text(text))
            if case .closed(let name) = change {
                close()
                guard let match = index.exact(name) else { return false }
                // The closing colon is held back, so only the first colon and the name are on screen.
                insert(match, replacing: name.count + 1)
                return true
            }
            apply(change)
        }
        return false
    }

    private func apply(_ change: Shortcode.Change) {
        switch change {
        case .none: break
        case .ended, .closed: close()
        case .gif(let words): findGifs(words)
        case .query(let query):
            matches = query.count >= Shortcode.minimumLength ? index.search(query, uses: Settings.uses) : []
            selected = 0
            search?.cancel()
            popup.model.gifs = nil
            refresh()
        }
    }

    /// Nil means that the key is ordinary typing.
    private func handleGifKey(_ key: Int64, _ words: String) -> Bool? {
        let gifs = shownGifs
        switch key {
        case 36, 76, 48:
            // Hold Return back even with no results, or the search words go to the other person.
            if gifs.isEmpty { return true }
            accept(selected)
            return true
        case 53:
            reset()
            return true
        case 123, 124, 125, 126:
            guard !gifs.isEmpty else { return nil }
            let step = [123: -1, 124: 1, 125: GifGrid.columns, 126: -GifGrid.columns][key]!
            if gifs.indices.contains(selected + step) {
                selected += step
                popup.model.selected = selected
            }
            return true
        default:
            return nil
        }
    }

    private var shownGifs: [Gif] {
        if case .results(let gifs) = popup.model.gifs { return gifs }
        return []
    }

    private func findGifs(_ words: String) {
        search?.cancel()
        matches = []
        let words = words.trimmingCharacters(in: .whitespaces)
        guard Klipy.key != nil else { return show(.message("Add your Klipy key in the Moge menu")) }
        guard words.count >= 2 else { return show(.message("Search KLIPY")) }
        if let gifs = found[words.lowercased()] {
            selected = 0
            show(.results(gifs))
            search = Task { [weak self] in await self?.loadThumbs(gifs) }
            return
        }
        if shownGifs.isEmpty { show(.message("Searching…")) }
        search = Task { [weak self] in
            // Wait for a pause in the typing, because a free key allows few searches each hour.
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            do {
                let gifs = try await Klipy.search(words)
                guard let self else { return }
                if !gifs.isEmpty { self.found[words.lowercased()] = gifs }
                guard !Task.isCancelled else { return }
                self.selected = 0
                self.show(gifs.isEmpty ? .message("No GIFs for “\(words)”") : .results(gifs))
                await self.loadThumbs(gifs)
            } catch {
                guard !Task.isCancelled else { return }
                self?.show(.message(error.localizedDescription))
            }
        }
    }

    private func loadThumbs(_ gifs: [Gif]) async {
        await withTaskGroup(of: (String, Data?).self) { group in
            for gif in gifs where popup.model.thumbs[gif.id] == nil {
                group.addTask { (gif.id, try? await Klipy.download(gif.thumb)) }
            }
            for await (id, data) in group {
                if let data, let image = NSImage(data: data) { popup.model.thumbs[id] = image }
            }
        }
    }

    private func show(_ state: GifState) {
        popup.model.gifs = state
        refresh()
    }

    private func insert(_ gif: Gif, typed: Int) {
        let app = NSWorkspace.shared.frontmostApplication?.processIdentifier
        Caret.distance(backTo: Shortcode.gifCommand, typed: typed) { count in
            Inserter.delete(count)
            Task { @MainActor in
                guard let file = try? await Klipy.file(for: gif) else { NSSound.beep(); return }
                // Do not paste into a different app if the person has moved on.
                guard NSWorkspace.shared.frontmostApplication?.processIdentifier == app else { return }
                Inserter.paste(file: file)
            }
        }
    }

    private func refresh() {
        guard !matches.isEmpty || popup.model.gifs != nil else { popup.hide(); return }
        popup.model.matches = matches
        popup.model.selected = selected
        popup.model.tone = Settings.tone
        if let caret { popup.show(at: caret); return }
        let current = session
        Caret.find { [weak self] rect in
            guard let self, self.session == current, !self.matches.isEmpty || self.popup.model.gifs != nil else { return }
            self.caret = rect
            self.popup.show(at: rect)
        }
    }

    private func move(_ step: Int) {
        selected = (selected + step + matches.count) % matches.count
        popup.model.selected = selected
    }

    private func accept(_ i: Int) {
        if let words = code.gifWords {
            let gifs = shownGifs
            guard gifs.indices.contains(i) else { return }
            reset()
            insert(gifs[i], typed: Shortcode.gifCommand.count + 1 + words.count)
            return
        }
        guard matches.indices.contains(i), let query = code.query else { return }
        let match = matches[i]
        reset()
        insert(match, replacing: query.count + 1)
    }

    private func insert(_ match: Match, replacing count: Int) {
        Settings.uses[match.emoji.names[0], default: 0] += 1
        let text = match.emoji.character(tone: Settings.tone)
        // Wait until the tap has returned, so the held key is settled first.
        DispatchQueue.main.async { Inserter.replace(characters: count, with: text) }
    }

    private func reset() {
        _ = code.handle(.reset)
        close()
    }

    private func close() {
        session += 1
        matches = []
        selected = 0
        caret = nil
        search?.cancel()
        popup.hide()
        popup.model.gifs = nil
        popup.model.thumbs = [:]
    }
}
