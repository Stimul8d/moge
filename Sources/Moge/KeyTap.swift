import AppKit

/// Sees each key press before the front app does, and can hold it back.
final class KeyTap {
    static let ownEventMark: Int64 = 0x4D4F4745

    /// Return true to hold the event back from the front app.
    var onEvent: ((CGEventType, CGEvent) -> Bool)?
    private var port: CFMachPort?

    func start() -> Bool {
        let types: [CGEventType] = [.keyDown, .leftMouseDown, .rightMouseDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        let callback: CGEventTapCallBack = { _, type, event, info in
            let tap = Unmanaged<KeyTap>.fromOpaque(info!).takeUnretainedValue()
            // macOS switches a slow tap off, and never switches it back on.
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let port = tap.port { CGEvent.tapEnable(tap: port, enable: true) }
                return Unmanaged.passUnretained(event)
            }
            if event.getIntegerValueField(.eventSourceUserData) == KeyTap.ownEventMark {
                return Unmanaged.passUnretained(event)
            }
            return tap.onEvent?(type, event) == true ? nil : Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        self.port = port
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }
}

extension CGEvent {
    var typedText: String {
        var length = 0
        var units = [UniChar](repeating: 0, count: 8)
        keyboardGetUnicodeString(maxStringLength: units.count, actualStringLength: &length, unicodeString: &units)
        return String(utf16CodeUnits: units, count: length)
    }
}

enum Inserter {
    /// Deletes the typed shortcode, then types the emoji. The clipboard is not touched.
    static func replace(characters: Int, with text: String) {
        delete(characters)
        press(0, text: text)
    }

    static func delete(_ characters: Int) {
        for _ in 0..<characters { press(51) }
    }

    /// Pastes a file, then puts back what was on the clipboard.
    @MainActor
    static func paste(file: URL) {
        let board = NSPasteboard.general
        let before = (board.pasteboardItems ?? []).map { old in
            let copy = NSPasteboardItem()
            for type in old.types { if let data = old.data(forType: type) { copy.setData(data, forType: type) } }
            return copy
        }
        let item = NSPasteboardItem()
        item.setString(file.absoluteString, forType: .fileURL)
        // Clipboard managers skip items with this type.
        item.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        board.clearContents()
        board.writeObjects([item])
        let ours = board.changeCount
        press(9, flags: .maskCommand)
        // The front app reads the clipboard in its own time, and gives no signal when it is done.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard board.changeCount == ours else { return }
            board.clearContents()
            if !before.isEmpty { board.writeObjects(before) }
        }
    }

    private static let source = CGEventSource(stateID: .privateState)

    private static func press(_ key: CGKeyCode, text: String? = nil, flags: CGEventFlags = []) {
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down) else { continue }
            // Shift can still be down from the colon, and Shift changes what Delete does.
            event.flags = flags
            event.setIntegerValueField(.eventSourceUserData, value: KeyTap.ownEventMark)
            if let text {
                let units = Array(text.utf16)
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            }
            event.post(tap: .cgSessionEventTap)
        }
    }
}
