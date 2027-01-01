//
//  File:      TileDetailView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Everything behind one tile of a machine's dashboard, as the Mac app's cards.
//  Notes:     A half-height sheet where iOS has them (16 on), so an upright phone keeps the rest of the dashboard in view.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct TileDetailView: View {
    @ObservedObject var fleet: FleetModel
    let machineID: String
    let kind: MachineTile.Kind
    @Environment(\.dismiss) private var dismiss

    private var entry: FleetEntry? { fleet.entries.first { $0.id == machineID } }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: Space.card) {
                    if let entry, let m = entry.metrics {
                        cards(m, fleet.poller.history[machineID] ?? []).opacity(entry.status == .live ? 1 : 0.4)
                    } else if let entry {
                        Text(fleet.explanation(entry)).font(Theme.font(.body)).foregroundStyle(Theme.dim)
                            .padding(.top, Space.page)
                    }
                }
                .padding(.horizontal, Space.section)
                .padding(.bottom, Space.section)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(entry?.displayName ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .navigationViewStyle(.stack)
        .halfHeight()
    }

    @ViewBuilder private func cards(_ m: MachineMetrics, _ history: [FleetSample]) -> some View {
        if m.kind == "mac" { macCards(m, history) } else { otherCards(m, history) }
    }

    @ViewBuilder private func macCards(_ m: MachineMetrics, _ history: [FleetSample]) -> some View {
        switch kind {
        case .cpu:
            IdentityLines(m: m)
            CPUCard(m: m, history: history)
            sensors(m, history)
        case .gpu:
            if let gpu = m.gpus.first { AcceleratorCard(m: m, gpu: gpu, history: history) }
        case .memory:
            MemoryBandwidthCard(memory: m.memory, apple: m.apple, history: history)
        case .storage:
            NetworkDiskCard(io: m.io, disks: m.disks ?? [], history: history)
        case .processes, .containers:
            ProcessCard(processes: m.processes ?? [])
        case .ai:
            RuntimeCard(m: m)
        }
    }

    /// Nothing for a machine that sends no temperatures: a VM, or an agent before 1.7.0.
    @ViewBuilder private func sensors(_ m: MachineMetrics, _ history: [FleetSample]) -> some View {
        let heat = m.temperatureSample
        if m.kind == "mac" || !heat.groups.isEmpty {
            SensorsCard(temperature: heat, thermal: m.thermalSample, history: history)
        }
    }

    @ViewBuilder private func otherCards(_ m: MachineMetrics, _ history: [FleetSample]) -> some View {
        switch kind {
        case .cpu:
            IdentityLines(m: m)
            HostCard(m: m, history: history)
            sensors(m, history)
        case .gpu:
            GPUCards(m: m, history: history)
        case .memory:
            HostCard(m: m, history: history)
            sensors(m, history)
            if !m.gpus.isEmpty { GPUCards(m: m, history: history) }
        case .ai:
            RuntimeCard(m: m)
            if !m.gpus.isEmpty { GPUCards(m: m, history: history) }
        case .storage:
            StorageCard(m: m)
        case .processes, .containers:
            ContainersCard(m: m)
        }
    }
}

/// What the machine is, as the Mac app's headers say it; a Mac adds what it draws.
private struct IdentityLines: View {
    let m: MachineMetrics

    var body: some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            if let apple = m.apple {
                HStack(spacing: Space.card) {
                    Text(apple.chip).foregroundStyle(Theme.dim)
                    Spacer(minLength: 0)
                    let figure = apple.powerSample.headerFigure
                    if let label = figure.label { Text(label).font(Theme.font(.detail)).foregroundStyle(Theme.faint) }
                    Text(figure.value).font(Theme.font(.emphasis)).foregroundStyle(Theme.dim)
                }
                .font(Theme.font(.body))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            }
            Group {
                Text(FleetReadout.hardware(m, namingChip: false))
                Text("\(m.os) · agent \(m.agentVersion)")
            }
            .font(Theme.font(.detail))
            .foregroundStyle(Theme.faint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.tight)
    }
}

private extension View {
    @ViewBuilder func halfHeight() -> some View {
        if #available(iOS 16, *) { presentationDetents([.medium, .large]) } else { self }
    }
}
