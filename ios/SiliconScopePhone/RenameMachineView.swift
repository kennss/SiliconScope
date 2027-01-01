//
//  File:      RenameMachineView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Gives a machine a name of the user's own in this list.
//  Notes:     A sheet, because a text field in an alert needs iOS 16. Only the label changes, never the
//             pairing key, so the token and the pinned certificate stay (FleetNicknameStore).
//
import SwiftUI
import SiliconScopeFleet

struct RenameMachineView: View {
    let poller: FleetPoller
    let entry: FleetEntry
    @Environment(\.dismiss) private var dismiss
    @State private var name: String

    init(poller: FleetPoller, entry: FleetEntry) {
        self.poller = poller
        self.entry = entry
        _name = State(initialValue: entry.displayName)
    }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    TextField("Name", text: $name).disableAutocorrection(true)
                } footer: {
                    Text("A name for this device's own list. Leave it empty to go back to the name the machine reports.")
                }
            }
            .navigationTitle("Rename machine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        poller.rename(name, forPairingKey: entry.pairingKey)
                        dismiss()
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}
