import CoreGraphics
import Foundation

@main
struct DeskAndLockTests {
    @MainActor static func main() async throws {
        let suite = "com.keyreative.porta.tests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(TabletMode.saved(in: defaults) == .mirror)
        defaults.set("unknown", forKey: TabletMode.preferenceKey)
        precondition(TabletMode.saved(in: defaults) == .mirror)
        defaults.set(TabletMode.extend.rawValue, forKey: TabletMode.preferenceKey)
        precondition(TabletMode.saved(in: UserDefaults(suiteName: suite)!) == .extend)
        precondition(DisplayPlan(mode: .mirror, physical: 3) == .mirror(3))
        precondition(DisplayPlan(mode: .extend, physical: 3) == .extend)
        for mode in TabletMode.allCases { precondition(DisplayPlan(mode: mode, physical: nil) == .travel) }
        precondition(DesktopAccess(session: nil) == .inactive)
        precondition(DesktopAccess(session: [:]) == .inactive)
        precondition(DesktopAccess(session: [kCGSessionOnConsoleKey as String: false]) == .inactive)
        precondition(DesktopAccess(session: [kCGSessionOnConsoleKey as String: true]) == .available)
        precondition(DesktopAccess(session: [kCGSessionOnConsoleKey as String: true, "CGSSessionScreenIsLocked": true]) == .locked)

        // Produce a real series of host headers for the Android parser test.
        var statuses = [DesktopAccess.locked, .locked, .inactive, .available].makeIterator()
        var record = Data()
        try await DesktopAccess.waitForDesktop(state: { statuses.next()! }, interval: .milliseconds(1)) { _, packet in
            record.append(packet)
        }
        precondition(Array(record) == [0,0,0,0,1, 0,0,0,0,1, 0,0,0,0,2])
        record.append(contentsOf: [1, 7, 128, 4, 176]) // HEVC, 1920 × 1200
        try record.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

        try await DesktopAccess.waitForDesktop(state: { .available }) { _, _ in
            preconditionFailure("Unlocked session emitted a wait record")
        }
        let waiting = Task { @MainActor in
            try await DesktopAccess.waitForDesktop(state: { .locked }) { _, _ in }
        }
        await Task.yield()
        waiting.cancel()
        do { try await waiting.value; preconditionFailure("Cancelled wait entered streaming") }
        catch is CancellationError { }
        print("Desk preference, display roles, lock detection, unlock and cancellation passed")
    }
}
