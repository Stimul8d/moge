import AppKit

/// Lets the pop-up stay open while macOS takes a picture of it.
enum Screenshot {
    static let bundleID = "com.apple.screencaptureui"

    /// Command-Shift with 3, 4, 5 or 6.
    static func isShortcut(_ event: CGEvent) -> Bool {
        event.flags.contains([.maskCommand, .maskShift])
            && [20, 21, 23, 22].contains(event.getIntegerValueField(.keyboardEventKeycode))
    }

    /// True if the screenshot tool has a window at this point, in global display coordinates.
    static func covers(_ point: CGPoint) -> Bool {
        let tools = Set(NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).map(\.processIdentifier))
        guard !tools.isEmpty,
              let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
        else { return false }
        return windows.contains { window in
            guard let pid = window[kCGWindowOwnerPID as String] as? pid_t, tools.contains(pid),
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds) else { return false }
            return rect.contains(point)
        }
    }
}
