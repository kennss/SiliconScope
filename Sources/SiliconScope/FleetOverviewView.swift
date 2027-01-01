//
//  File:      FleetOverviewView.swift
//  Created:   2026-07-22
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The Fleet pane: every machine at once (FleetGrid, shared with the iPad app), THIS MAC first. With no remote
//             machine yet, the page carries the install command (copyable) and a link to docs/fleet.md.
//  Notes:     The local tile comes from FleetMonitor.localMetrics/localHistory, the others from its entries and history.
//
import SwiftUI
import SiliconScopeCore

struct FleetOverviewView: View {
    let fleet: FleetMonitor
    let onSelect: (String) -> Void      // tapped a remote machine → open its detail
    let onSelectLocal: () -> Void       // tapped This Mac → open the local dashboard

    var body: some View {
        ScrollView {
            FleetGrid(entries: fleet.entries, history: fleet.history,
                      local: fleet.localMetrics.map { ($0, fleet.localHistory) },
                      onSelect: { onSelect($0.id) }, onSelectLocal: onSelectLocal)

            if fleet.entries.isEmpty { emptyFleet }
        }
        .background(Theme.bg)
        .foregroundStyle(Theme.text)
        .navigationTitle("Fleet")
    }

    /// The one screen everyone who opens Fleet sees before adding anything, so it carries the whole
    /// way in: the command, what to do with what it prints, and the manual for every other case.
    /// Few people read a README; this is where the feature is found.
    private var emptyFleet: some View {
        VStack(spacing: Space.row) {
            HStack(spacing: Space.row) {
                ProgressView().controlSize(.small)
                Text("Searching for other agents on your network…")
                    .font(Theme.font(.caption)).foregroundStyle(.secondary)
            }
            Text("To add a machine, run this on it (Linux or macOS):")
                .font(Theme.font(.caption)).foregroundStyle(.secondary)
            HStack(spacing: Space.row) {
                Text(Self.installCommand)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled).lineLimit(1).truncationMode(.middle)
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(Self.installCommand, forType: .string)
                } label: { Image(systemName: "doc.on.doc") }
                    .buttonStyle(.borderless).help("Copy command")
            }
            .padding(.horizontal, Space.section).padding(.vertical, Space.row)
            .background(RoundedRectangle(cornerRadius: Radius.panel).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: Radius.panel).strokeBorder(Theme.border, lineWidth: 1))
            Text("It prints an sscope://pair… link. Paste it into Add machine… at the bottom of the sidebar.")
                .font(Theme.font(.caption)).foregroundStyle(.secondary)
            Text("Another Mac you use: turn on Settings → Share this Mac to Fleet there.")
                .font(Theme.font(.caption)).foregroundStyle(.tertiary)
            Link("Fleet manual: GPU boxes, cloud servers over Tailscale, troubleshooting",
                 destination: Self.manualURL)
                .font(Theme.font(.caption))
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity).padding(.horizontal, Space.page).padding(.bottom, Space.page)
    }

    static let installCommand =
        "curl -fsSL https://raw.githubusercontent.com/kennss/SiliconScope/main/scripts/install-agent.sh | sh"
    static let manualURL = URL(string: "https://github.com/kennss/SiliconScope/blob/main/docs/fleet.md")!
}
