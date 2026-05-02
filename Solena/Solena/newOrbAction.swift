// newOrbAction.swift
// Actions the Orb can trigger based on detected intent

import Foundation

public enum OrbAction: Equatable {
    case openPanic
    case openBreathing(preset: BreathPreset?)
    case openGrounding
    case openCalmMenu
    case openJournal
    case openUplift
    case openInsights
    case openSettings
}

public protocol OrbActionRouting {
    func perform(_ action: OrbAction)
}

public extension Notification.Name {
    static let switchToCalmTab = Notification.Name("SwitchToCalmTab")
    static let switchToPanicTab = Notification.Name("SwitchToPanicTab")
    static let switchToJournalTab = Notification.Name("SwitchToJournalTab")
    static let switchToInsightsTab = Notification.Name("SwitchToInsightsTab")
    static let switchToSettingsTab = Notification.Name("SwitchToSettingsTab")
}

public final class RuleBasedOrbActionRouter: OrbActionRouting {
    public init() {}

    public func perform(_ action: OrbAction) {
        switch action {
        case .openPanic:
            NotificationCenter.default.post(name: .switchToPanicTab, object: nil)
            NotificationCenter.default.post(name: Notification.Name("ShowPanicFlow"), object: nil)
        case .openBreathing(let preset):
            NotificationCenter.default.post(name: Notification.Name("ShowBreathingMenu"), object: preset?.rawValue ?? "")
        case .openGrounding:
            NotificationCenter.default.post(name: .switchToCalmTab, object: nil)
            NotificationCenter.default.post(name: Notification.Name("ShowGrounding"), object: nil)
        case .openCalmMenu:
            NotificationCenter.default.post(name: .switchToCalmTab, object: nil)
            NotificationCenter.default.post(name: Notification.Name("ShowCalmMenu"), object: nil)
        case .openJournal:
            NotificationCenter.default.post(name: .switchToJournalTab, object: nil)
            NotificationCenter.default.post(name: Notification.Name("ShowJournal"), object: nil)
        case .openUplift:
            NotificationCenter.default.post(name: Notification.Name("ShowQuickCalm"), object: nil)
        case .openInsights:
            NotificationCenter.default.post(name: .switchToInsightsTab, object: nil)
        case .openSettings:
            NotificationCenter.default.post(name: Notification.Name("ShowSupport"), object: nil)
        }
    }
}

