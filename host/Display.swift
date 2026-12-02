import CoreGraphics
import Foundation

enum Displays {
    static func physicalMain() throws -> CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 64)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success else {
            throw HostError("WindowServer display enumeration failed")
        }
        let candidates = ids.prefix(Int(count)).filter { id in
            let model = CGDisplayModelNumber(id)
            // 'virt' is WindowServer's synthesized headless display.
            return CGDisplayVendorNumber(id) != 0x4B44 && model != 0x76697274 && model != .max
        }
        return candidates.first(where: { $0 == CGMainDisplayID() }) ?? candidates.first
    }

    @MainActor static func travel() async throws -> VirtualDisplay {
        guard try physicalMain() == nil,
              let vd = VirtualDisplay(name: "Porta Display", serial: 0x4b440001,
                                      sizeMillimeters: CGSize(width: 228, height: 143), maxPixels: 1920),
              await vd.apply(pixelWidth: 1920, pixelHeight: 1200, hidpi: false, refreshHz: 60)
        else { throw HostError("Virtual display setup failed or physical monitor appeared") }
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
