import CoreGraphics
import Foundation

enum Displays {
    private static func online() throws -> [CGDirectDisplayID] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 64)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success else {
            throw HostError("WindowServer display enumeration failed")
        }
        return Array(ids.prefix(Int(count)))
    }

    static func physicalMain() throws -> CGDirectDisplayID? {
        let candidates = try online().filter { id in
            let model = CGDisplayModelNumber(id)
            // 'virt' is WindowServer's synthesized headless display.
            return CGDisplayVendorNumber(id) != 0x4B44 && model != 0x76697274 && model != .max
        }
        return candidates.first(where: { $0 == CGMainDisplayID() }) ?? candidates.first
    }

    @MainActor private static func tablet(serial: UInt32) async throws -> VirtualDisplay {
        guard let vd = VirtualDisplay(name: "Porta Display", serial: serial,
                                      sizeMillimeters: CGSize(width: 228, height: 143), maxPixels: 1920),
              await vd.apply(pixelWidth: 1920, pixelHeight: 1200, hidpi: false, refreshHz: 60)
        else { throw HostError("Could not register the tablet display mode") }
        try Task.checkCancellation()
        return vd
    }

    static func isSecondary(_ id: CGDirectDisplayID) -> Bool {
        CGDisplayIsActive(id) != 0 && CGMainDisplayID() != id && CGDisplayIsInMirrorSet(id) == 0
    }

    @MainActor static func extended() async throws -> VirtualDisplay {
        guard try physicalMain() != nil else { throw HostError("Monitor disconnected") }
        let originalMain = CGMainDisplayID()
        // A separate identity keeps the headless primary arrangement out of the desk layout.
        let vd = try await tablet(serial: 0x4b440002)
        let id = vd.displayID
        guard try physicalMain() != nil, CGDisplayIsOnline(originalMain) != 0 else {
            throw HostError("Monitor changed during display registration")
        }
        let currentMain = CGMainDisplayID()
        guard currentMain == originalMain || currentMain == id else { throw HostError("Primary monitor changed") }
        if isSecondary(id) { return vd }
        // WindowServer ordinarily restores the user's layout. Repair only an unexpected
        // mirrored or primary tablet, moving it to the right of the existing desktops.
        let others = try online().filter { $0 != id && CGDisplayIsActive($0) != 0 }
        let mainBounds = CGDisplayBounds(originalMain)
        let right = others.map { CGDisplayBounds($0).maxX }.max() ?? mainBounds.maxX
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { throw HostError("Display arrangement unavailable") }
        guard (CGDisplayIsInMirrorSet(id) == 0 || CGConfigureDisplayMirrorOfDisplay(config, id, kCGNullDirectDisplay) == .success),
              CGConfigureDisplayOrigin(config, id, Int32(right - mainBounds.minX), 0) == .success,
              (CGMainDisplayID() == originalMain || CGConfigureDisplayOrigin(config, originalMain, 0, 0) == .success)
        else { CGCancelDisplayConfiguration(config); throw HostError("Could not arrange the secondary display") }
        guard CGCompleteDisplayConfiguration(config, .forSession) == .success,
              isSecondary(id), CGMainDisplayID() == originalMain else {
            throw HostError("Secondary display verification failed")
        }
        return vd
    }

    @MainActor static func travel() async throws -> VirtualDisplay {
        guard try physicalMain() == nil else { throw HostError("Physical monitor connected") }
        let vd = try await tablet(serial: 0x4b440001)
        guard try physicalMain() == nil else { throw HostError("Physical screen arrived during registration") }
        if CGMainDisplayID() != vd.displayID {
            guard try physicalMain() == nil else { throw HostError("Physical monitor connected") }
            let old = CGMainDisplayID()
            var config: CGDisplayConfigRef?
            guard CGBeginDisplayConfiguration(&config) == .success else { throw HostError("Display configuration unavailable") }
            if old != 0 && CGDisplayIsOnline(old) != 0 &&
                CGConfigureDisplayOrigin(config, old, 1920, 0) != .success {
                CGCancelDisplayConfiguration(config)
                throw HostError("Could not move the headless placeholder")
            }
            let safeToCommit: Bool
            do { safeToCommit = try physicalMain() == nil } catch { safeToCommit = false }
            guard safeToCommit, CGConfigureDisplayOrigin(config, vd.displayID, 0, 0) == .success else {
                CGCancelDisplayConfiguration(config)
                throw HostError("Primary display change cancelled")
            }
            guard CGCompleteDisplayConfiguration(config, .forSession) == .success,
                  CGMainDisplayID() == vd.displayID else { throw HostError("Primary display verification failed") }
        }
        return vd
    }
}

struct HostError: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}
