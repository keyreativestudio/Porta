import Foundation

final class Bridge {
    private let wireless: Bool
    private let serial: String
    private let onState: (String) -> Void
    static let endpoint = "tcp:43872"
    private let queue = DispatchQueue(label: "com.keyreative.porta.adb", qos: .utility)
    private let adb: String
    private var timer: DispatchSourceTimer?
    private var last: String?
    init(adb: String, serial: String, wireless: Bool, onState: @escaping (String) -> Void) {
        self.wireless = wireless
        self.adb = adb
        self.serial = serial
        self.onState = onState
    }

    // Only this serial is addressed. A hung adb invocation must not block later checks.
    private func run(_ args: [String]) -> String? {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: adb)
        p.arguments = ["-s", serial] + args
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        let done = DispatchSemaphore(value: 0)
        p.terminationHandler = { _ in done.signal() }
        do { try p.run() } catch { return nil }
        if done.wait(timeout: .now() + 4) == .timedOut {
            p.terminate()
            return nil
        }
        guard p.terminationStatus == 0 else { return nil }
        return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    func start() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 3)
        timer.setEventHandler { [weak self] in self?.tick() }
        timer.resume()
        self.timer = timer
    }
    func stop(completion: @escaping () -> Void) {
        timer?.cancel()
        queue.async { [self] in
            let ep = Self.endpoint
            let mappings = run(["reverse", "--list"]) ?? ""
            if mappings.split(separator: "\n").contains(where: {
                $0.split(separator: " ").suffix(2).map(String.init) == [ep, ep]
            }) {
                _ = run(["reverse", "--remove", ep])
            }
            DispatchQueue.main.async { completion() }
        }
    }
    private func tick() {
        guard timer?.isCancelled == false else { return }
        var state = "Waiting for paired tablet"
        let transport = wireless ? "Wi-Fi" : "USB"
        let ready: Bool
        if wireless {
            ready = serial.hasPrefix("adb-") && serial.hasSuffix("._adb-tls-connect._tcp") && run(["get-state"]) == "device"
        } else {
            let path = run(["get-devpath"]) ?? ""
            ready = !path.isEmpty && path != "unknown" && (!path.contains(":") || path.hasPrefix("usb:"))
        }
        if ready {
            let ep = Self.endpoint
            if let mappings = run(["reverse", "--list"]) {
                let fields = mappings.split(separator: "\n").map { $0.split(separator: " ").map(String.init) }
                if fields.contains(where: { Array($0.suffix(2)) == [ep,ep] }) {
                    state = "\(transport) ready · Waiting for receiver"
                } else if run(["reverse","--no-rebind",ep,ep]) != nil {
                    state = "\(transport) ready · Waiting for receiver"
                } else { state = "\(transport) tunnel unavailable or port in use" }
            }
        }
        if state != last {
            last = state
            Log.info(state)
            let message = state
            DispatchQueue.main.async { self.onState(message) }
        }
    }
}
