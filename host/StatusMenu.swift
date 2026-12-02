import AppKit

final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let status: () -> String
    var onQuit: (() -> Void)?
    private let modeChanged: () -> Void

    init(status: @escaping () -> String, modeChanged: @escaping () -> Void) {
        self.status = status
        self.modeChanged = modeChanged
        super.init()
        item.button?.image = NSImage(systemSymbolName: "display.2", accessibilityDescription: "Porta Host")
        item.button?.toolTip = "Porta Host"
        item.menu = menu
        menu.delegate = self
        menuNeedsUpdate(menu)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let title = NSMenuItem(title: "Porta Host", action: nil, keyEquivalent: "")
        title.attributedTitle = NSAttributedString(string: title.title, attributes: [.font: NSFont.boldSystemFont(ofSize: 14)])
        menu.addItem(title)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        menu.addItem(withTitle: "v\(version) · Keyreative Studio", action: nil, keyEquivalent: "")
        let line = CGPreflightScreenCaptureAccess() ? status() : "Screen Recording permission required"
        menu.addItem(withTitle: line, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        let modes = NSMenu(title: "Tablet Mode")
        for mode in TabletMode.allCases {
            let option = modes.addItem(withTitle: mode.rawValue, action: #selector(selectMode(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = mode.rawValue
            option.state = mode == TabletMode.saved() ? .on : .off
        }
        menu.addItem(withTitle: "Tablet Mode", action: nil, keyEquivalent: "").submenu = modes
        menu.addItem(.separator())
        menu.addItem(withTitle: "Screen Recording Settings…", action: #selector(permissions), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Show Host Log", action: #selector(showLog), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Porta Host", action: #selector(quitHost), keyEquivalent: "q").target = self
    }
    @objc private func quitHost() {
        if (try? Displays.physicalMain()) == nil {
            let alert = NSAlert()
            alert.messageText = "Disconnect your tablet display?"
            alert.informativeText = "Quitting will leave the Mac without a screen. Reconnect a monitor to reopen Porta Host."
            alert.addButton(withTitle: "Cancel")
            alert.addButton(withTitle: "Quit Porta Host")
            guard alert.runModal() == .alertSecondButtonReturn else { return }
        }
        onQuit?()
    }
    @objc private func selectMode(_ item: NSMenuItem) {
        guard let name = item.representedObject as? String, let mode = TabletMode(rawValue: name),
              mode != TabletMode.saved() else { return }
        UserDefaults.standard.set(mode.rawValue, forKey: TabletMode.preferenceKey)
        modeChanged()
    }
    @objc private func permissions() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
    @objc private func showLog() {
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Porta/host.log")
        NSWorkspace.shared.activateFileViewerSelecting([file])
    }
}
