// ScrollSplit menu bar app: separate natural/regular scrolling for mouse and trackpad.
import Cocoa
import IOKit
import ServiceManagement

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem!
    private let multitouch = Multitouch()
    private var port: IONotificationPortRef?

    func applicationDidFinishLaunching(_: Notification) {
        UserDefaults.standard.register(defaults: ["mouseNatural": false, "trackpadNatural": true])
        mouseNatural = UserDefaults.standard.bool(forKey: "mouseNatural")
        trackpadNatural = UserDefaults.standard.bool(forKey: "trackpadNatural")

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "arrow.up.arrow.down",
                                     accessibilityDescription: "ScrollSplit")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu

        multitouch.scan()
        watchForDevices()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(rescan), name: NSWorkspace.didWakeNotification, object: nil)

        if !startTap() {
            // Shows the system prompt that leads to Accessibility settings.
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
        // Picks up newly granted permission and changes made in System Settings.
        let timer = Timer(timeInterval: 2, repeats: true) { _ in
            _ = startTap()
            systemNatural = readSystemNatural()
        }
        RunLoop.main.add(timer, forMode: .common)
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("SwipeScrollDirectionDidChangeNotification"),
            object: nil, queue: .main) { _ in systemNatural = readSystemNatural() }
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
            let app = Unmanaged<App>.fromOpaque(context!).takeUnretainedValue()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { app.rescan() }
        }
        IOServiceAddMatchingNotification(
            port, kIOFirstMatchNotification, IOServiceMatching("AppleMultitouchDevice"),
            added, Unmanaged.passUnretained(self).toOpaque(), &iterator)
        while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector?, on: Bool = false) {
            let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
            entry.target = self
            entry.state = on ? .on : .off
            menu.addItem(entry)
        }
        if !startTap() {
            add("Not working: allow Accessibility…", #selector(openAccessibility))
            menu.addItem(.separator())
        }
        add("Natural scrolling: Mouse", #selector(toggleMouse), on: mouseNatural)
        add("Natural scrolling: Trackpad", #selector(toggleTrackpad), on: trackpadNatural)
        menu.addItem(.separator())
        add("Open at Login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add("Quit ScrollSplit", #selector(quit))
    }

    @objc private func toggleMouse() {
        mouseNatural.toggle()
        UserDefaults.standard.set(mouseNatural, forKey: "mouseNatural")
    }

    @objc private func toggleTrackpad() {
        trackpadNatural.toggle()
        UserDefaults.standard.set(trackpadNatural, forKey: "trackpadNatural")
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @objc private func openAccessibility() {
        NSWorkspace.shared.open(URL(string:
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

switch CommandLine.arguments.dropFirst().first {
case "--selftest":
    exit(selfTest() ? 0 : 1)
case "--devices":
    Multitouch().scan(listen: false).forEach { print($0) }
default:
    let app = NSApplication.shared
    let delegate = App()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
