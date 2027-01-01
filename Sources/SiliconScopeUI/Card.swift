//
//  File:      Card.swift
//  Created:   2026-06-08
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A dashboard card: title, rows, and a graph that fills what the rows leave. With it, what the Mac app adds to
//             one: the menu-bar pin in its title and the Hide item of its context menu.
//  Notes:     Cards are neutral (no per-card colours) so data, not chrome, carries the eye. Without `cardControls` in the
//             environment a card has no pin and nothing to hide it with, which is how the iPad app shows it.
//
import SwiftUI
import SiliconScopeFleet

/// How a dashboard card hides itself. The dashboard sets one on each of its cards; anywhere else
/// (the Process Inspector) it is nil and the card has no Hide item.
public struct CardHideAction: Sendable {
    let perform: @MainActor @Sendable () -> Void
}

/// What an app lets its user do with a dashboard card beyond reading it. Only the Mac app has any: it has a
/// menu bar to pin a card to, and a Settings window to bring a hidden one back from.
public struct CardControls: Sendable {
    /// A reading with a menu-bar item of its own.
    public enum Pin: Sendable { case battery, cpu, gpu, memory, network, disk, sensors }

    let pin: @MainActor @Sendable (Pin) -> Binding<Bool>
    let hide: @MainActor @Sendable (DashboardCard) -> Void

    public init(pin: @escaping @MainActor @Sendable (Pin) -> Binding<Bool>,
                hide: @escaping @MainActor @Sendable (DashboardCard) -> Void) {
        self.pin = pin; self.hide = hide
    }
}

public extension EnvironmentValues {
    @Entry var cardHideAction: CardHideAction? = nil
    @Entry var cardControls: CardControls? = nil
}

/// The card header's "Hide" context menu — absent, not empty, when the card cannot be hidden.
private struct CardHideMenu: ViewModifier {
    let title: String
    let action: CardHideAction?
    func body(content: Content) -> some View {
        if let action {
            content
                .contentShape(Rectangle())
                .contextMenu { Button("Hide \(title)") { action.perform() } }
        } else {
            content
        }
    }
}

public struct Card<Content: View, Graph: View>: View {
    @Environment(\.cardHideAction) private var hideAction
    let title: String
    var menuBarPin: Binding<Bool>? = nil   // when set, a switch in the title promotes the card to the menu bar
    var alert: Color? = nil                // non-nil → warning state: colored border (memory pressure / GPU throttle)
    @ViewBuilder var content: Content
    /// Optional graph that fills the card's spare space BELOW the content (in-flow, fill: true), so a
    /// card with few Bars uses its full lower area instead of leaving a gap (#24). It sits in a
    /// FIXED-height row, so it absorbs content changes by shrinking/growing rather than resizing the
    /// card. Graphless cards pass EmptyView (collapses; content stays top-aligned).
    @ViewBuilder var graph: Graph

    public init(title: String, menuBarPin: Binding<Bool>? = nil, alert: Color? = nil,
         @ViewBuilder content: () -> Content,
         @ViewBuilder graph: () -> Graph) {
        self.title = title
        self.menuBarPin = menuBarPin
        self.alert = alert
        self.content = content()
        self.graph = graph()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            HStack(spacing: Space.row) {
                CardTitle(title)
                Spacer(minLength: 0)
                if let pin = menuBarPin { MenuBarPin(isOn: pin) }
            }
            // The header only: AI Workload and Processes rows carry context menus of their own.
            // Settings › Dashboard lists every card, hidden ones included, to bring one back.
            .modifier(CardHideMenu(title: title, action: hideAction))
            // Rows flow top-down at natural height, then the graph (when present) fills the space
            // BELOW them — so a card with few Bars (e.g. CPU) uses its full lower area instead of
            // leaving a gap above a short bottom-pinned chart (#24). Graphless cards pass EmptyView,
            // which collapses; the row's minHeight + clip keep a tall graph from spilling past the card.
            content
            graph
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, Space.cardGraphGap)   // breathing room between the last Bar and the chart (~one Bar tall)
        }
        .cardSurface(alert: alert)
    }
}

extension Card where Graph == EmptyView {
    /// Graphless card (most cards): keeps existing `Card(title:) { ... }` call sites working.
    public init(title: String, menuBarPin: Binding<Bool>? = nil, alert: Color? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, menuBarPin: menuBarPin, alert: alert, content: content, graph: { EmptyView() })
    }
}

/// Small, unobtrusive toggle in a card title — promotes the card to its own menu-bar item.
/// A compact icon button (a full switch overpowers the card header).
public struct MenuBarPin: View {
    @Binding var isOn: Bool

    public init(isOn: Binding<Bool>) { _isOn = isOn }

    public var body: some View {
        Button { isOn.toggle() } label: {
            Image(systemName: isOn ? "menubar.rectangle" : "rectangle.dashed")
                .font(.system(size: Icon.medium))
                .foregroundStyle(isOn ? Theme.accent : Theme.faint)
        }
        .buttonStyle(.plain)
        .help(isOn ? "Showing in the menu bar — click to hide" : "Show this in the menu bar")
    }
}
