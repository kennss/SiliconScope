//
//  File:      CardControls+Mac.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What this app lets a dashboard card do beyond showing its readings: pin one to the menu bar, and hide the card.
//             The cards themselves are in SiliconScopeUI, shared with the iPad app.
//  Notes:     A pin is derived from the menu-bar item store, not a stored Bool (#27). Hiding writes the stored set directly, so
//             the change reaches every @AppStorage reader (the dashboard, Settings, the container that wakes the monitor).
//
import SwiftUI
import SiliconScopeCore

private struct MacCardControls: ViewModifier {
    @ObservedObject private var menuBarItems = MenuBarItemsModel.shared

    func body(content: Content) -> some View {
        content.environment(\.cardControls, CardControls(
            pin: { MenuBarItemsModel.shared.pin($0.metric) },
            hide: { DashboardCardVisibility.setShown($0, false, in: .standard) }))
    }
}

private extension CardControls.Pin {
    var metric: MetricKind {
        switch self {
        case .battery: return .battery
        case .cpu:     return .cpu
        case .gpu:     return .gpu
        case .memory:  return .memory
        case .network: return .network
        case .disk:    return .disk
        case .sensors: return .sensors
        }
    }
}

extension View {
    /// Gives the dashboard inside this view its menu-bar pins and Hide items.
    func macCardControls() -> some View { modifier(MacCardControls()) }
}
