import AppKit
import ApplicationServices
import MogeCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var engine: Engine?
    private var running = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        item.button?.image = Icon.smirk()
        item.button?.setAccessibilityLabel("Moge")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu

        NSApp.mainMenu = editMenu()
        Klipy.removeOldFiles()

        guard let index = EmojiIndex.bundled() else { fatalError("emoji.json is missing from the app") }
        engine = Engine(index: index)
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        startWhenAllowed()
    }

    private func startWhenAllowed() {
        running = AXIsProcessTrusted() && engine?.start() == true
        item.button?.appearsDisabled = !running
        NSLog("Moge: %@", running ? "watching for shortcodes" : "waiting for Accessibility permission")
        guard !running else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.startWhenAllowed() }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !running {
            add("Allow Moge in Accessibility…", #selector(openPrivacy), to: menu)
            menu.addItem(.separator())
        }
        if let front = NSWorkspace.shared.frontmostApplication, let id = front.bundleIdentifier {
            let row = add("Use in \(front.localizedName ?? id)", #selector(toggleApp(_:)), to: menu)
            row.representedObject = id
            row.state = Settings.isOn(in: id) ? .on : .off
        }
        let tones = NSMenu()
        for (i, hand) in ["👋", "👋🏻", "👋🏼", "👋🏽", "👋🏾", "👋🏿"].enumerated() {
            let row = add(hand, #selector(pickTone(_:)), to: tones)
            row.tag = i
            row.state = Settings.tone == i ? .on : .off
        }
        let tone = NSMenuItem(title: "Skin Tone", action: nil, keyEquivalent: "")
        tone.submenu = tones
        menu.addItem(tone)
        if Klipy.builtInKey == nil {
            add(Klipy.key == nil ? "Add Klipy Key…" : "Change Klipy Key…", #selector(askForKey), to: menu)
        }
        add("Open at Login", #selector(toggleLogin), to: menu).state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Moge", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
        let row = NSMenuItem(title: title, action: action, keyEquivalent: "")
        row.target = self
        menu.addItem(row)
        return row
    }

    /// A menu bar app has no Edit menu, and without one Command-V does nothing in a text field.
    private func editMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let holder = NSMenuItem()
        holder.submenu = edit
        let main = NSMenu()
        main.addItem(NSMenuItem())
        main.addItem(holder)
        return main
    }

    @objc private func askForKey() {
        let alert = NSAlert()
        alert.messageText = "Klipy API key"
        alert.informativeText = "Create a platform at partner.klipy.com and paste its API key here. Moge keeps it in your keychain."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.placeholderString = "API key"
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let key = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        Task { @MainActor in
            let answer = NSAlert()
            do {
                _ = try await Klipy.search("hello", key: key)
                try Klipy.save(key)
                answer.messageText = "GIF search is ready"
                answer.informativeText = "Type /gif and what you want, for example /gif facepalm"
            } catch {
                answer.messageText = "The key was not saved"
                answer.informativeText = error.localizedDescription
            }
            answer.runModal()
        }
    }

    @objc private func openPrivacy() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    @objc private func toggleApp(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        Settings.set(sender.state != .on, in: id)
    }

    @objc private func pickTone(_ sender: NSMenuItem) { Settings.tone = sender.tag }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
