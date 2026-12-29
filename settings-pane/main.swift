// ScrollSplit Helper: background process started at login. No Dock or menu bar presence.
import Cocoa
import IOKit

let settingsDomain = "local.scrollsplit" as CFString

func readSettings() {
    CFPreferencesAppSynchronize(settingsDomain)
    mouseNatural = CFPreferencesCopyAppValue("mouseNatural" as CFString, settingsDomain) as? Bool ?? false
    trackpadNatural = CFPreferencesCopyAppValue("trackpadNatural" as CFString, settingsDomain) as? Bool ?? true
    systemNatural = readSystemNatural()
}

final class Helper: NSObject, NSApplicationDelegate {
    private let multitouch = Multitouch()
    private var port: IONotificationPortRef?

    func applicationDidFinishLaunching(_: Notification) {
        readSettings()
        multitouch.scan()
        watchForDevices()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(rescan), name: NSWorkspace.didWakeNotification, object: nil)

        if !refresh() {
            // Shows the system prompt that leads to Accessibility settings.
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
        let timer = Timer(timeInterval: 2, repeats: true) { [unowned self] _ in _ = refresh() }
        RunLoop.main.add(timer, forMode: .common)

        for name in ["local.scrollsplit.changed", "SwipeScrollDirectionDidChangeNotification"] {
            DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name(name), object: nil, queue: .main) { _ in readSettings() }
        }
    }

    /// Re-reads settings, starts or stops the tap, and publishes status for the pane.
    private func refresh() -> Bool {
        readSettings()
        let working = startTap()
        CFPreferencesSetAppValue("working" as CFString, working as CFBoolean, settingsDomain)
        CFPreferencesAppSynchronize(settingsDomain)
        return working
    }

    @objc private func rescan() { multitouch.scan() }

    /// A Bluetooth mouse drops off when it sleeps; reattach when it returns.
    private func watchForDevices() {
        port = IONotificationPortCreate(kIOMainPortDefault)
        guard let port = port else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(),
                           IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .commonModes)
        var iterator: io_iterator_t = 0
        let added: IOServiceMatchingCallback = { context, iterator in
            while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
            let app = Unmanaged<Helper>.fromOpaque(context!).takeUnretainedValue()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { app.rescan() }
        }
        IOServiceAddMatchingNotification(
            port, kIOFirstMatchNotification, IOServiceMatching("AppleMultitouchDevice"),
            added, Unmanaged.passUnretained(self).toOpaque(), &iterator)
        while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
    }
}

switch CommandLine.arguments.dropFirst().first {
case "--selftest":
    exit(selfTest() ? 0 : 1)
case "--devices":
    Multitouch().scan(listen: false).forEach { print($0) }
default:
    let app = NSApplication.shared
    let delegate = Helper()
    app.delegate = delegate
    app.setActivationPolicy(.prohibited)
    app.run()
}
