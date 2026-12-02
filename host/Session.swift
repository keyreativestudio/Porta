import AppKit
import CryptoKit
import Network
import IOKit.pwr_mgt
import CoreMedia

// Connection, capture lifetime and frame accounting all run on the main queue.
final class Session {
    let socket: NWConnection
    let onAuthenticated: (Session) -> Bool
    let onClosed: (Session) -> Void
    private let key: P256.Signing.PublicKey
    private let nonce = Data((0..<32).map { _ in UInt8.random(in: 0...255) })
    private(set) var authenticated = false
    var displayStatus: String? {
        guard frameCount > 0, let encoder else { return nil }
        let mode = travelDisplay == nil ? "Desktop" : "Travel"
        return "\(mode) · \(encoder.width) × \(encoder.height)"
    }
    private var closed = false
    private var source: CGDirectDisplayID = 0
    private var travelDisplay: VirtualDisplay?
    private var encoder: VideoEncoder?
    private var capture: ScreenCapturer?
    private var latest: CVPixelBuffer?
    private var dirty = false
    private var forceKey = true
    private var outstanding = 0
    private var idleRepeats = 0
    private var timer: DispatchSourceTimer?
    private var lastPeer = ProcessInfo.processInfo.systemUptime
    private var lastHeartbeat = 0.0
    private var assertion = IOPMAssertionID(0)
    private var frameCount = 0

    init(_ socket: NWConnection, key: P256.Signing.PublicKey,
         accept: @escaping (Session) -> Bool, closed: @escaping (Session) -> Void) {
        self.socket = socket; self.key = key; onAuthenticated = accept; onClosed = closed
    }

    func start() {
        socket.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready: self.challenge()
            case .failed, .cancelled: self.close()
            default: break
            }
        }
        socket.start(queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now()+5) { [weak self] in
            if self?.authenticated == false { self?.close() }
        }
    }

    private func read(_ length: Int, _ next: @escaping (Data) -> Void) {
        socket.receive(minimumIncompleteLength: length, maximumLength: length) { [weak self] data, _, _, error in
            guard let self, !self.closed else { return }
            guard error == nil, let data, data.count == length else { self.close(); return }
            next(data)
        }
    }
    private func send(_ bytes: Data) {
        socket.send(content: bytes, completion: .contentProcessed { [weak self] error in
            if error != nil { self?.close() }
        })
    }
    private func challenge() {
        send(Data("KD01".utf8) + nonce)
        read(2) { [weak self] header in
            guard let self else { return }
            let choice = header[0], size = Int(header[1])
            guard let codec = Codec(rawValue: choice), (8...80).contains(size) else { self.close(); return }
            self.read(size) { [weak self] raw in
                guard let self, let signature = try? P256.Signing.ECDSASignature(derRepresentation: raw),
                      self.key.isValidSignature(signature, for: Data("KD01".utf8) + self.nonce + Data([choice])),
                      self.onAuthenticated(self) else { self?.close(); return }
                self.authenticated = true
                guard CGPreflightScreenCaptureAccess(), !Self.locked else { self.close(); return }
                Task { @MainActor in
                    do { try await self.configure(codec) } catch { Log.error("Session setup: \(error)"); self.close() }
                }
            }
        }
    }
    static var locked: Bool {
        let d = CGSessionCopyCurrentDictionary() as? [String: Any]
        return d == nil || d?["CGSSessionScreenIsLocked"] as? Bool == true || d?["kCGSessionOnConsoleKey"] as? Bool == false
    }

    @MainActor private func configure(_ requested: Codec) async throws {
        guard !closed else { return }
        if let physical = try Displays.physicalMain() { source = physical }
        else {
            let vd = try await Displays.travel()
            guard !closed else { return }
            source = vd.displayID
            travelDisplay = vd
        }
        guard let mode = CGDisplayCopyDisplayMode(source) else { throw HostError("No source mode") }
        let scale = min(1, 1920.0/Double(mode.pixelWidth), 1200.0/Double(mode.pixelHeight))
        let w = max(2, Int(Double(mode.pixelWidth)*scale)/2*2), h = max(2, Int(Double(mode.pixelHeight)*scale)/2*2)
        func make(_ codec: Codec) throws -> VideoEncoder {
            try VideoEncoder(codec: codec, width: w, height: h, fps: 60, bitrateKbps: 24000,
                onOutput: { [weak self] frame in DispatchQueue.main.async { self?.encoded(frame) } },
                onDrop: { [weak self] in DispatchQueue.main.async { self?.credit(); self?.forceKey = true } })
        }
        if requested == .hevc { encoder = try? make(.hevc) }
        if encoder == nil { encoder = try make(.h264) }
        guard let enc = encoder else { throw HostError("VideoToolbox unavailable") }
        send(Data([enc.codec.rawValue, UInt8(w >> 8), UInt8(w & 255), UInt8(h >> 8), UInt8(h & 255)]))
        Log.info("Capture display=\(source) primary=\(CGMainDisplayID()) travel=\(travelDisplay != nil) \(w)x\(h) codec=\(enc.codec) hardware=\(enc.isHardware)")
        let cap = ScreenCapturer(settings: .init(source: .display(source), width: w, height: h, fps: 60,
                                                  showsCursor: true, captureAudio: false),
            onVideo: { [weak self] pb, _ in DispatchQueue.main.async { self?.received(pb) } },
            onAudio: { _ in }, onStop: { [weak self] _ in DispatchQueue.main.async { self?.close() } })
        capture = cap
        cap.start { [weak self, weak cap] error in DispatchQueue.main.async {
            if self?.closed != false { cap?.stop(); return }
            if let error { Log.error("Capture failed: \(error)"); self?.close() }
        } }
        IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
              IOPMAssertionLevel(kIOPMAssertionLevelOn), "Porta USB session" as CFString, &assertion)
        readControl()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now()+0.15, repeating: 0.15)
        timer.setEventHandler { [weak self] in self?.tick() }
        timer.resume()
        self.timer = timer
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        if now-lastPeer > 12 || Self.locked { close(); return }
        if now-lastHeartbeat > 2 {
            do {
                let physical = try Displays.physicalMain()
                if (travelDisplay == nil ? physical != source : physical != nil || CGMainDisplayID() != source) {
                    close(); return
                }
            } catch { close(); return }
            send(Data(repeating: 0, count: 4))
            lastHeartbeat = now
        }
        if idleRepeats > 0 && outstanding < 3 {
            idleRepeats -= 1; dirty = true; pump()
        }
    }
    private func readControl() {
        socket.receive(minimumIncompleteLength: 1, maximumLength: 64) { [weak self] bytes, _, done, error in
            guard let self, !self.closed else { return }
            guard error == nil, let bytes, !bytes.isEmpty else { self.close(); return }
            self.lastPeer = ProcessInfo.processInfo.systemUptime
            for byte in bytes {
                switch byte {
                case 1: self.credit()
                case 2: self.forceKey = true; self.dirty = true; self.pump()
                case 3: break
                default: self.close(); return
                }
            }
            if done { self.close() } else { self.readControl() }
        }
    }
    private func received(_ pb: CVPixelBuffer) {
        guard !closed else { return }
        latest = pb; dirty = true; idleRepeats = 4; pump()
    }
    private func pump() {
        guard !closed, dirty, outstanding < 3, let pb = latest, let encoder else { return }
        dirty = false; outstanding += 1
        let pts = CMTime(seconds: ProcessInfo.processInfo.systemUptime, preferredTimescale: 1_000_000)
        encoder.encode(pb, pts: pts, forceKeyframe: forceKey)
        forceKey = false
    }
    private func credit() { outstanding = max(0, outstanding-1); pump() }
    private func encoded(_ frame: VideoEncoder.Output) {
        guard !closed else { return }
        var size = UInt32(frame.accessUnit.count | (frame.keyframe ? 0x80000000 : 0)).bigEndian
        send(withUnsafeBytes(of: &size) { Data($0) } + frame.accessUnit)
        frameCount += 1
        if frameCount == 1 { Log.info("First encoded frame sent") }
    }
    func close() {
        guard !closed else { return }
        closed = true; timer?.cancel(); socket.cancel()
        capture?.stop(); capture = nil; encoder = nil; latest = nil
        travelDisplay = nil
        if assertion != 0 { IOPMAssertionRelease(assertion) }
        if authenticated { Log.info("Session closed after \(frameCount) encoded frames") }
        onClosed(self)
    }
}
