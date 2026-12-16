import Foundation

enum Settings {
    private static let store = UserDefaults.standard

    /// Apps with their own shortcodes, and apps where a colon is a command.
    private static let offByDefault: Set<String> = [
        "com.tinyspeck.slackmacgap", "com.hnc.Discord",
        "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "net.kovidgoyal.kitty",
        "dev.warp.Warp-Stable", "org.alacritty", "com.github.wez.wezterm",
        "com.apple.dt.Xcode", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92", "dev.zed.Zed",
    ]

    static var tone: Int {
        get { store.integer(forKey: "tone") }
        set { store.set(newValue, forKey: "tone") }
    }

    static var uses: [String: Int] {
        get { store.dictionary(forKey: "uses") as? [String: Int] ?? [:] }
        set { store.set(newValue, forKey: "uses") }
    }

    static func isOn(in bundleID: String?) -> Bool {
        guard let bundleID else { return true }
        let choices = store.dictionary(forKey: "apps") as? [String: Bool] ?? [:]
        return choices[bundleID] ?? !offByDefault.contains(bundleID)
    }

    static func set(_ on: Bool, in bundleID: String) {
        var choices = store.dictionary(forKey: "apps") as? [String: Bool] ?? [:]
        choices[bundleID] = on
        store.set(choices, forKey: "apps")
    }
}
