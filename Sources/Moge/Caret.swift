import AppKit
import ApplicationServices

enum Caret {
    private static let queue = DispatchQueue(label: "moge.caret", qos: .userInteractive)

    /// Finds the caret off the main thread, because a slow app would otherwise delay every key press.
    static func find(_ done: @escaping @MainActor (NSRect) -> Void) {
        queue.async {
            let found = locate()
            DispatchQueue.main.async {
                MainActor.assumeIsolated { done(found.map(flip) ?? fallback()) }
            }
        }
    }

    /// How many characters to delete to remove `start` and all that follows it.
    /// Autocorrect can change the words after they are typed, so the typed count is only the fallback.
    static func distance(backTo start: String, typed: Int, _ done: @escaping @MainActor (Int) -> Void) {
        queue.async {
            let found = textBeforeCaret(typed + 20).flatMap { text in
                text.range(of: start, options: [.backwards, .caseInsensitive]).map { text[$0.lowerBound...].count }
            }
            DispatchQueue.main.async { MainActor.assumeIsolated { done(found ?? typed) } }
        }
    }

    private static func textBeforeCaret(_ length: Int) -> String? {
        guard let element = focusedElement(), let selected = value(element, kAXSelectedTextRangeAttribute),
              CFGetTypeID(selected) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        guard AXValueGetValue(selected as! AXValue, .cfRange, &range), range.length == 0 else { return nil }
        let start = max(range.location - length, 0)
        var wanted = CFRange(location: start, length: range.location - start)
        guard let parameter = AXValueCreate(.cfRange, &wanted) else { return nil }
        var result: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element, kAXStringForRangeParameterizedAttribute as CFString, parameter, &result) == .success else { return nil }
        return result as? String
    }

    private static func locate() -> CGRect? {
        guard let element = focusedElement() else { return nil }
        return textBounds(element) ?? frame(element)
    }

    private static func focusedElement() -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.25)
        guard let focused = value(system, kAXFocusedUIElementAttribute),
              CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        let element = focused as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.25)
        return element
    }

    private static func textBounds(_ element: AXUIElement) -> CGRect? {
        guard let selected = value(element, kAXSelectedTextRangeAttribute),
              CFGetTypeID(selected) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        guard AXValueGetValue(selected as! AXValue, .cfRange, &range) else { return nil }
        // Many apps give no size for an empty range, so the character before the caret is better.
        for probe in [CFRange(location: max(range.location - 1, 0), length: 1), range] {
            var probe = probe
            guard let parameter = AXValueCreate(.cfRange, &probe) else { continue }
            var result: CFTypeRef?
            guard AXUIElementCopyParameterizedAttributeValue(
                element, kAXBoundsForRangeParameterizedAttribute as CFString, parameter, &result) == .success,
                let result, CFGetTypeID(result) == AXValueGetTypeID() else { continue }
            var rect = CGRect.zero
            if AXValueGetValue(result as! AXValue, .cgRect, &rect), rect.height > 2, rect.height < 200 { return rect }
        }
        return nil
    }

    private static func frame(_ element: AXUIElement) -> CGRect? {
        guard let p = value(element, kAXPositionAttribute), let s = value(element, kAXSizeAttribute),
              CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(p as! AXValue, .cgPoint, &origin)
        AXValueGetValue(s as! AXValue, .cgSize, &size)
        guard size.height > 2 else { return nil }
        if size.height < 200 { return CGRect(origin: origin, size: size) }
        // Some terminals, such as Herdr, give only their window. The prompt is usually low in the middle.
        return CGRect(x: origin.x + size.width / 2 - 130, y: origin.y + max(size.height - 120, 0), width: 1, height: 16)
    }

    private static func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var result: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &result) == .success ? result : nil
    }

    /// Accessibility measures from the top of the main screen, and AppKit from the bottom.
    private static func flip(_ r: CGRect) -> NSRect {
        let height = NSScreen.screens.first?.frame.height ?? 0
        return NSRect(x: r.minX, y: height - r.maxY, width: r.width, height: r.height)
    }

    private static func fallback() -> NSRect {
        NSRect(origin: NSEvent.mouseLocation, size: CGSize(width: 1, height: 16))
    }
}
