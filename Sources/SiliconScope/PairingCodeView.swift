//
//  File:      PairingCodeView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A machine's pairing link as a QR code for the iPhone app: this Mac's in Settings → Share this Mac to
//             Fleet, and a paired machine's from its row in the Devices sidebar, since a server has no screen.
//  Notes:     Only ever shown when asked for, since whoever photographs it can read that machine's metrics.
//
import SwiftUI
import SiliconScopeCore

struct PairingCodeView: View {
    let link: PairingLink
    /// What the user calls the machine.
    let name: String

    var body: some View {
        VStack(spacing: Space.section) {
            QRCodeView(link.url)
                .frame(width: UIScale.scaled(220), height: UIScale.scaled(220))
                .clipShape(RoundedRectangle(cornerRadius: Radius.card))
                .accessibilityElement()
                .accessibilityLabel("Pairing code for \(name)")
            Text(name).font(Theme.font(.body, .strong)).lineLimit(1)
            Text("In SiliconScope on the iPhone, tap + and then Scan QR code. The code contains the machine's token, so treat it like a password.")
                .font(Theme.font(.caption)).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: UIScale.scaled(240))
        .padding()
    }
}
