import CoreGraphics
import Foundation

enum DesktopAccess: UInt8 {
    case available = 0
    case locked = 1
    case inactive = 2

    init(session: [String: Any]?) {
        if session?["CGSSessionScreenIsLocked"] as? Bool == true { self = .locked }
        else if session?[kCGSessionOnConsoleKey as String] as? Bool == true { self = .available }
        else { self = .inactive }
    }

    static var current: Self { Self(session: CGSessionCopyCurrentDictionary() as? [String: Any]) }

    // Codec zero is reserved for a status record before the normal five-byte video configuration.
    @MainActor static func waitForDesktop(state: () -> Self = { .current },
                                          interval: Duration = .seconds(2),
                                          onWaiting: (Self, Data) -> Void) async throws {
        while true {
            try Task.checkCancellation()
            let access = state()
            if access == .available { return }
            onWaiting(access, Data([0, 0, 0, 0, access.rawValue]))
            try await Task.sleep(for: interval)
        }
    }
}
