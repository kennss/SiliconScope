//
//  File:      AddMachineView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Adds a machine, or pairs one that was found on the network. Scanning a Mac's QR code does it at once;
//             a pairing link fills in everything; without one, an address and a token can be typed.
//  Notes:     The link's name is the machine's pairing key and can't be edited here, but its address can: a
//             Mac prints its home address, and reaching it from outside needs its Tailscale one. The token is
//             a secret, so it is never shown, only whether there is one.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct AddMachineView: View {
    let poller: FleetPoller
    /// The listed machine to pair, or nil to add one.
    let machine: FleetEntry?
    @Environment(\.dismiss) private var dismiss

    @State private var pasted = ""          // a pairing link, or just the token when pairing
    @State private var link: PairingLink?
    @State private var host = ""
    @State private var port = "7799"
    @State private var name = ""
    @State private var token = ""
    @State private var isScanning = false

    init(poller: FleetPoller, machine: FleetEntry?, link: PairingLink?) {
        self.poller = poller
        self.machine = machine
        if let link {
            _link = State(initialValue: link)
            _host = State(initialValue: link.host)
            _port = State(initialValue: String(link.port))
        }
    }

    var body: some View {
        NavigationView {
            Group {
                if isScanning { ScanCodeView(onLink: scanned) } else { form }
            }
            .navigationTitle(isScanning ? "Scan QR code" : machine.map { "Pair \($0.displayName)" } ?? "Add machine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if isScanning { isScanning = false } else { dismiss() } }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if !isScanning {
                        Button(machine == nil ? "Add" : "Pair") { commit(); dismiss() }.disabled(!canCommit)
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private var form: some View {
        Form {
            if let link {
                linkSection(link)
                addressSection
            } else {
                scanSection
                pasteSection
                if machine == nil { typedSection }
            }
        }
    }

    // MARK: - Sections

    private var scanSection: some View {
        Section {
            Button { isScanning = true } label: { Label("Scan QR code", systemImage: "qrcode.viewfinder") }
        } footer: {
            Text("SiliconScope on a Mac shows the code: for that Mac in Settings, under Share this Mac to Fleet, and for the machines paired with it in the Devices list, with a right-click.")
        }
    }

    private var pasteSection: some View {
        Section {
            field(machine == nil ? "sscope://pair?…" : "Pairing link or token", text: $pasted)
                .onChange(of: pasted) { absorb($0) }
            Button("Paste") { if let text = UIPasteboard.general.string { pasted = text } }
        } header: {
            Text("Pairing link")
        } footer: {
            Text(machine == nil
                 ? "The agent installer prints it. It contains the machine's token, so treat it like a password."
                 : "The agent installer prints a link. For a Mac that shares from the SiliconScope app, copy the token in its Settings. Treat either like a password.")
        }
    }

    private func linkSection(_ link: PairingLink) -> some View {
        Section {
            HStack {
                Text("Machine").foregroundColor(.secondary)
                Spacer()
                Text(link.name).lineLimit(1)
            }
            if isForAnotherMachine {
                Text("This link is for another machine.").foregroundColor(Palette.State.critical.color)
            } else {
                Label("The link includes the token", systemImage: "checkmark.seal.fill").foregroundColor(Palette.State.good.color)
            }
            Button("Use another link") { self.link = nil; pasted = "" }
        } header: {
            Text("Pairing link")
        }
    }

    private var addressSection: some View {
        Section {
            addressFields
        } header: {
            Text("Address")
        } footer: {
            Text(Tailnet.contains(trimmed(host))
                 ? "A Tailscale address: it works anywhere while Tailscale is on."
                 : "An address at home works only there. A machine on Tailscale with an up-to-date agent also tells this iPhone its Tailscale address, which is used when you are away. Otherwise enter that address (100.x…) here.")
        }
    }

    private var typedSection: some View {
        Section {
            addressFields
            field("Name (optional)", text: $name)
            SecureField("Token", text: $token)
        } header: {
            Text("Or enter it yourself")
        } footer: {
            Text("Use the name the machine shows on your home network, if it is listed there too, so it stays one machine.")
        }
    }

    @ViewBuilder private var addressFields: some View {
        HStack {
            Text("Host").foregroundColor(.secondary)
            field("100.x… or a name", text: $host).multilineTextAlignment(.trailing)
        }
        HStack {
            Text("Port").foregroundColor(.secondary)
            field("7799", text: $port).keyboardType(.numberPad).multilineTextAlignment(.trailing)
        }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text)
            .font(.system(.body, design: .monospaced))
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)
    }

    // MARK: - Adding

    private func trimmed(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var portNumber: Int? { Int(trimmed(port)).flatMap { (1...65_535).contains($0) ? $0 : nil } }
    private var isForAnotherMachine: Bool { machine.map { $0.pairingKey != link?.name } ?? false }

    private var canCommit: Bool {
        if link == nil, machine != nil { return !trimmed(pasted).isEmpty }
        return !trimmed(host).isEmpty && portNumber != nil && !(link != nil && isForAnotherMachine)
    }

    /// Pointing the camera at a machine's code is asking for that machine, so it is added without another question,
    /// unlike a link that was opened. One for another machine than is being paired is shown instead.
    private func scanned(_ scanned: PairingLink) {
        isScanning = false
        absorb(scanned)
        if canCommit { commit(); dismiss() }
    }

    private func absorb(_ text: String) {
        if let parsed = PairingLink(text) { absorb(parsed) }
    }

    private func absorb(_ parsed: PairingLink) {
        link = parsed
        host = parsed.host
        port = String(parsed.port)
    }

    private func commit() {
        let host = trimmed(host), token = trimmed(token)
        if let link, let portNumber {
            poller.applyPairingLink(PairingLink(name: link.name, host: host, port: portNumber, token: link.token,
                                                tailnetAddress: link.tailnetAddress))
        } else if let machine {
            poller.pair(name: machine.pairingKey, token: trimmed(pasted))
        } else if let portNumber {
            let name = trimmed(name).isEmpty ? host : trimmed(name)
            if token.isEmpty {
                poller.addManual(name: name, host: host, port: portNumber)
            } else {
                poller.applyPairingLink(PairingLink(name: name, host: host, port: portNumber, token: token))
            }
        }
    }
}
