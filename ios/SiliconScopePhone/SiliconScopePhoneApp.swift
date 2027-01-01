//
//  File:      SiliconScopePhoneApp.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Entry point of the iPhone app: one window with the list of machines, polled only while it is
//             in front.
//  Notes:     Opening a pairing link only fills in the Add form. Any web page can open an sscope:// link,
//             so a machine is never added without the user saying so.
//
import SwiftUI
import SiliconScopeFleet

@main
struct SiliconScopePhoneApp: App {
    @StateObject private var fleet = FleetModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            FleetListView(fleet: fleet)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    if let link = PairingLink(url.absoluteString) { fleet.sheet = .add(link) }
                }
        }
        .onChange(of: phase) { phase in
            switch phase {
            case .active:     fleet.start()
            case .background: fleet.stop()
            default:          break   // the app switcher or a system prompt is over it; still on screen
            }
        }
    }
}
