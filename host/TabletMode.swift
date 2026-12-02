import CoreGraphics
import Foundation

enum TabletMode: String, CaseIterable {
    case mirror = "Mirror"
    case extend = "Extend"

    static let preferenceKey = "tabletMode"

    static func saved(in defaults: UserDefaults = .standard) -> Self {
        defaults.string(forKey: preferenceKey).flatMap(Self.init(rawValue:)) ?? .mirror
    }
}

enum DisplayPlan: Equatable {
    case mirror(CGDirectDisplayID)
    case extend
    case travel

    init(mode: TabletMode, physical: CGDirectDisplayID?) {
        guard let physical else { self = .travel; return }
        self = mode == .extend ? .extend : .mirror(physical)
    }

    var title: String {
        switch self {
        case .mirror: return "Mirror"
        case .extend: return "Extend"
        case .travel: return "Travel"
        }
    }
}
