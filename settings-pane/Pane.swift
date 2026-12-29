// ScrollSplit pane for System Settings. It only edits settings; the helper does the work.
import Cocoa
import PreferencePanes

@objc(ScrollSplitPane)
final class ScrollSplitPane: NSPreferencePane {
    private let domain = "local.scrollsplit" as CFString
    private let mouse = NSSwitch()
    private let trackpad = NSSwitch()
    private let status = NSTextField(wrappingLabelWithString: "")
    private let access = NSButton(title: "Open Accessibility Settings…", target: nil, action: nil)
    private var timer: Timer?

    override func loadMainView() -> NSView {
        func row(_ title: String, _ control: NSSwitch, _ key: String) -> NSView {
            control.target = self
            control.action = #selector(changed(_:))
            control.identifier = NSUserInterfaceItemIdentifier(key)
            let label = NSTextField(labelWithString: title)
            let spacer = NSView()
            spacer.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
            let stack = NSStackView(views: [label, spacer, control])
            stack.widthAnchor.constraint(equalToConstant: 440).isActive = true
            return stack
        }
        access.target = self
        access.action = #selector(openAccessibility)
        status.textColor = .secondaryLabelColor
        status.preferredMaxLayoutWidth = 440

        let stack = NSStackView(views: [
            row("Natural scrolling for mouse", mouse, "mouseNatural"),
            row("Natural scrolling for trackpad", trackpad, "trackpadNatural"),
            status, access,
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false

        let view = NSView(frame: NSRect(x: 0, y: 0, width: 600, height: 220))
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 24),
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])
        mainView = view
        refresh()
        return view
    }

    override func didSelect() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
    }

    override func willUnselect() {
        timer?.invalidate()
        timer = nil
    }

    private func bool(_ key: String, default fallback: Bool) -> Bool {
        CFPreferencesCopyAppValue(key as CFString, domain) as? Bool ?? fallback
    }

    private func refresh() {
        CFPreferencesAppSynchronize(domain)
        mouse.state = bool("mouseNatural", default: false) ? .on : .off
        trackpad.state = bool("trackpadNatural", default: true) ? .on : .off

        let running = !NSRunningApplication
            .runningApplications(withBundleIdentifier: "local.scrollsplit.helper").isEmpty
        let working = running && bool("working", default: false)
        status.stringValue = working ? "Active."
            : running ? "Not working yet: turn on ScrollSplit Helper in Accessibility."
            : "The background helper is not running. Log out and back in, or reinstall."
        access.isHidden = working || !running
    }

    @objc private func changed(_ sender: NSSwitch) {
        guard let key = sender.identifier?.rawValue else { return }
        CFPreferencesSetAppValue(key as CFString, (sender.state == .on) as CFBoolean, domain)
        CFPreferencesAppSynchronize(domain)
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("local.scrollsplit.changed"), object: nil, userInfo: nil,
            deliverImmediately: true)
    }

    @objc private func openAccessibility() {
        NSWorkspace.shared.open(URL(string:
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}
