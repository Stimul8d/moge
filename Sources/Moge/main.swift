import AppKit

let app = NSApplication.shared
if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), CommandLine.arguments.count > i + 1 {
    MainActor.assumeIsolated { Snapshot.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1])) }
    exit(0)
}
// `Moge --set-key` reads a Klipy key from standard input. Moge must save the key itself, or macOS asks before Moge can read it.
if CommandLine.arguments.contains("--set-key") {
    let key = (readLine() ?? "").trimmingCharacters(in: .whitespaces)
    let done = DispatchSemaphore(value: 0)
    Task.detached {
        do {
            let gifs = try await Klipy.search("facepalm", key: key)
            try Klipy.save(key)
            print("Saved. The test search found \(gifs.count) GIFs.")
        } catch {
            print("Not saved: \(error.localizedDescription)")
        }
        done.signal()
    }
    done.wait()
    exit(0)
}
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
