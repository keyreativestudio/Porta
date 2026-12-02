import AppKit
import CryptoKit
import Network

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
Log.echoToStderr = true
let store = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Library/Application Support/Porta")
if CommandLine.arguments.contains("--authorize") {
    app.activate(ignoringOtherApps: true)
    let granted = CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess()
    Log.info("Setup screen recording permission=\(granted)")
    exit(granted ? 0 : 1)
}
if CommandLine.arguments.contains("--status") {
    print("capture=\(CGPreflightScreenCaptureAccess()) main=\(CGMainDisplayID()) physical=\(String(describing: try Displays.physicalMain())) session=\(DesktopAccess.current) tabletMode=\(TabletMode.saved().rawValue)")
    exit(0)
}
if !CommandLine.arguments.contains("--serve") {
    if FileManager.default.fileExists(atPath: store.appendingPathComponent("pairing.plist").path) {
        let job = Process()
        job.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        job.arguments = ["kickstart", "gui/\(getuid())/com.keyreative.porta.host"]
        try job.run()
        job.waitUntilExit()
        if job.terminationStatus == 0 { exit(0) }
    }
    app.activate(ignoringOtherApps: true)
    let alert = NSAlert()
    alert.messageText = "Porta Host"
    alert.informativeText = "Run the setup installer once with your tablet connected. After login, use the display icon in the menu bar to see the USB connection and streaming status."
    alert.addButton(withTitle: "OK")
    alert.runModal()
    exit(0)
}
struct Pairing: Decodable { let adb: String; let serial: String; let publicKey: String; let wireless: Bool? }
let pairing = try PropertyListDecoder().decode(Pairing.self, from: Data(contentsOf: store.appendingPathComponent("pairing.plist")))
guard let keyData = Data(base64Encoded: pairing.publicKey) else { throw HostError("Invalid paired key. Rerun setup.") }
let key = try P256.Signing.PublicKey(derRepresentation: keyData)
var usbStatus = "Looking for paired tablet"
let bridge = Bridge(adb: pairing.adb, serial: pairing.serial, wireless: pairing.wireless ?? false) { usbStatus = $0 }
let params = NWParameters.tcp
params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: 43872)
let listener = try NWListener(using: params)
var sessions = [ObjectIdentifier: Session]()
weak var active: Session?
let statusMenu = StatusMenu(status: { active?.displayStatus ?? usbStatus }, modeChanged: { active?.modeChanged() })
var quitting = false
statusMenu.onQuit = {
    guard !quitting else { return }
    quitting = true
    listener.cancel()
    for session in Array(sessions.values) { session.close() }
    bridge.stop { exit(0) }
}
listener.newConnectionHandler = { conn in
    guard !quitting else { conn.cancel(); return }
    guard sessions.count < 8 else { conn.cancel(); return }
    let session = Session(conn, key: key, accept: { candidate in
        active?.close()
        active = candidate
        return true
    }, closed: { s in
        if active === s { active = nil }
        sessions.removeValue(forKey: ObjectIdentifier(s))
    })
    sessions[ObjectIdentifier(session)] = session
    session.start()
}
listener.stateUpdateHandler = { state in
    if case .failed(let error) = state { Log.error("Listener failed: \(error)"); exit(1) }
    if case .ready = state { Log.info("Listening on 127.0.0.1:43872. Screen Recording=\(CGPreflightScreenCaptureAccess())") }
}
let center = NSWorkspace.shared.notificationCenter
center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { _ in active?.close() }
center.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main) { _ in active?.sessionResigned() }
DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.screenIsLocked"),
    object: nil, queue: .main) { _ in active?.sessionResigned() }
bridge.start()
listener.start(queue: .main)
app.run()
