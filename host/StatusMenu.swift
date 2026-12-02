import AppKit

final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let status: () -> String

    init(status: @escaping () -> String) {
        self.status = status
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
        menu.addItem(withTitle: "v0.1.9 · Keyreative Studio", action: nil, keyEquivalent: "")
        let line = CGPreflightScreenCaptureAccess() ? status() : "Screen Recording permission required"
        menu.addItem(withTitle: line, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Screen Recording Settings…", action: #selector(permissions), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Show Host Log", action: #selector(showLog), keyEquivalent: "").target = self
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
