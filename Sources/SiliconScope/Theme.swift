//
//  File:      Theme.swift
//  Created:   2026-06-08
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What only the Mac app's design has: the card with its menu-bar pin and Hide item, the
//             line chart (Sparkline), menu-bar glyph sizes, the dashboard's grid and window
//             dimensions, and PopoverButtonStyle. The design itself — colours, type, spacing, charts,
//             meters, rows — is in SiliconScopeUI, shared with the iPhone app and re-exported to
//             this module from here. All in-app text is English.
//  Notes:     Cards are neutral (no per-card colors) so data — not chrome — carries the eye.
//             Bottleneck.color lives here (UI layer) so SiliconScopeCore stays SwiftUI-free.
//             Layout holds every fixed dimension, named by role; see docs/design-system.md.
//             Layout.Row's fixed-vs-minHeight comments are load-bearing (#23/#25/#16).
//             Charts: bars (one per sample) in every card, dropdown and Fleet view; Sparkline's
//             line only where bars cannot go — overlays, and the Inspector's memory. Line charts
//             take MetricsEngine.History.lineWindow samples; bar charts as many of
//             History.capacity as fit at a fixed pitch.
//             ⚠️ Live charts are SwiftUI Shapes, never a Canvas: a Canvas whose drawing is wider
//             than ~512 px and changes every tick leaves one RenderBox SurfacePool timer behind
//             per redraw (macOS 27.2, measured) — 287k timers and 1.2 GB after 4.5 days, the
//             idle-CPU growth. See docs/energy-optimization.md §4c.
//
import SwiftUI
import SiliconScopeCore
@_exported import SiliconScopeUI

/// Menu-bar glyph metrics — the AppKit rasterisers in `MenuBarGlyph` / `MenuBarIcon`.
///
/// A third type system, unavoidably: glyphs are drawn to `NSImage` with `NSFont`, not laid out by
/// SwiftUI, so they can use neither `Theme.Role` nor `Icon`. They are also bounded differently —
/// macOS fixes the menu-bar height, so a glyph can only ever grow WIDER (docs/design-system.md
/// §3.6), which is why glyph scale is capped separately from `ui.zoom`.
enum Glyph {
    /// Usable menu-bar height. Fixed by macOS — not a design choice, and **never scaled**.
    /// This is why glyph zoom only widens a glyph, and why `UIScale.glyph` is capped.
    static let height: CGFloat = 18
    /// The vertical per-character label ("C/P/U") that precedes every metric glyph.
    static var stackedLabel: CGFloat { g(6.5) }
    /// The combined "SS" glyph's label, one step larger than a per-metric one.
    static var comboLabel: CGFloat { g(7.5) }
    /// Two-line value rows (MEM / NET / SSD / SEN).
    static var value: CGFloat { g(8.5) }
    /// A single value row (`GlyphMode.value`). Larger than `value` because one row owns the whole
    /// 18 pt height — sizing a one-row glyph like a two-row one wastes half the menu bar.
    static var singleValue: CGFloat { g(11) }
    /// Battery percentage beside the battery body.
    static var batteryValue: CGFloat { g(9) }

    /// Glyph text scales on the capped glyph axis, and never past what the fixed 18 pt height can
    /// hold — two stacked value rows must still fit.
    private static func g(_ v: CGFloat) -> CGFloat { (v * UIScale.glyph * 2).rounded() / 2 }
}

/// Fixed layout dimensions, named by ROLE rather than by value.
///
/// Phase 0 of the design-system pass (docs/design-system.md §3.4): these are definitions only —
/// no call site uses them yet, so adding this type changes nothing on screen. Phases 2–3 migrate
/// the literals here and turn the values into functions of `ui.zoom`.
///
/// Why this exists at all: type size is NOT what blocks app zoom (#19) — fixed geometry is. The
/// dashboard carries 8 fixed/min heights and 39 fixed widths, and the grid is already at its
/// margin at zoom 1.0 (see `Row.dense` below). Scaling type without scaling these would re-run
/// #23/#25 and truncate every column to "…".
///
/// ⚠️ The fixed-height vs minHeight distinction in `Row` is SEMANTIC, not incidental. Each row
/// documents which it must be and why; collapsing them into "just row heights" is exactly how
/// #23/#25/#16 were introduced.
enum Layout {
    // Shared with the iPhone app (SiliconScopeUI, DesignTokens.swift).
    typealias Column = Sizes.Column
    typealias Meter = Sizes.Meter
    typealias Dot = Sizes.Dot
    static let hairline = Sizes.hairline

    /// Dashboard grid row heights (`DashboardView`). On the dashboard these are resting heights:
    /// a window with height to spare grows its rows from here (`FillingRows`), never below.
    enum Row {
        /// AI cockpit pair — **minHeight**. Content-driven, both cards are short.
        static var aiCockpit: CGFloat { UIScale.scaled(108) }
        /// SensorsCard in the narrow/remote variant — **minHeight**.
        static var sensorsNarrow: CGFloat { UIScale.scaled(120) }
        /// CPU + Accelerator — **explicit height, not content-driven**. Both cards carry a fill-graph that absorbs
        /// content changes by shrinking/growing, so the card size stays put (#24).
        static var graphed: CGFloat { UIScale.scaled(166) }
        /// CPU + Accelerator — about 80 % of `graphed`: the readings live in the wells' label
        /// strips, so there are no meter rows above the charts.
        static var wells: CGFloat { UIScale.scaled(132) }
        /// Memory/Bandwidth and Network/Disk — **minHeight, never a fixed height**. These cards
        /// are graphless (trends live inside the sections), and the dense Memory column's
        /// intrinsic height (~188 pt) can exceed a fixed 176 by a few points under some macOS
        /// versions' text metrics, spilling into the neighbouring card (#25, a re-run of #23).
        /// Growing to fit makes the overflow structurally impossible.
        /// **This is the row that bounds the zoom ceiling** (docs/design-system.md §7 Q1).
        static var dense: CGFloat { UIScale.scaled(176) }
        /// Sensors + Processes — **explicit height**. ProcessCard scrolls its list internally, so it
        /// needs a bounded height; a bare minHeight lets the whole list expand and balloons the window.
        static var scrolling: CGFloat { UIScale.scaled(196) }
    }

    /// Window, sheet and popover sizes.
    enum Surface {
        /// Per-metric menu-bar dropdowns (7 call sites, all identical).
        static var dropdownWidth: CGFloat { UIScale.scaled(260) }
        /// Ceiling for a scrolling list inside a dropdown (the sensor list), so a machine with
        /// many sensors cannot grow the popover past the screen.
        static var dropdownScrollMax: CGFloat { UIScale.scaled(320) }
        /// Combined "SS" dropdown — wider when the compact GPU layout is on.
        static var combinedWidth: CGFloat { UIScale.scaled(270) }
        static var combinedWidthCompactGPU: CGFloat { UIScale.scaled(340) }
        static var inspector: CGSize { CGSize(width: UIScale.scaled(460), height: UIScale.scaled(640)) }
        static var settingsWidth: CGFloat { UIScale.scaled(400) }
        static var settingsHeight: CGFloat { UIScale.scaled(710) }
        /// Settings grows when the AI-runtime section is expanded.
        static var settingsHeightExpanded: CGFloat { UIScale.scaled(820) }
        static var addMachineWidth: CGFloat { UIScale.scaled(440) }
        static var fleetDetailWidth: CGFloat { UIScale.scaled(400) }
        static var mainWindowMin: CGSize { CGSize(width: UIScale.scaled(640), height: UIScale.scaled(600)) }
    }

    /// Controls.
    enum Control {
        /// `PopoverButtonStyle` — uniform button height across every menu-bar surface.
        static var buttonHeight: CGFloat { UIScale.scaled(28) }
        /// Fleet overview tile minimum.
        static var tileMinHeight: CGFloat { UIScale.scaled(26) }
        /// Disclosure chevron / leading icon slots.
        static var chevronWidth: CGFloat { UIScale.scaled(16) }
        static var iconWidth: CGFloat { UIScale.scaled(15) }
    }

}

extension Bottleneck {
    /// UI accent for each verdict: neutral when fine, amber/green for the workload
    /// profiles, red for the two problem states. Kept out of KtopCore (no SwiftUI there).
    var color: Color {
        switch self {
        case .idle:             return Theme.faint
        case .gpuActive:        return Theme.accent
        case .computeBound:     return Theme.heat(0.4)   // GPU well-utilized — healthy
        case .bandwidthBound:   return Theme.heat(0.7)   // a known limiter, expected
        case .thermalThrottled: return Theme.heat(1)
        case .memoryPressured:  return Theme.heat(1)
        }
    }
}

extension MemoryBudget.Risk {
    /// UI accent: neutral when OK, amber when tight, red while swapping.
    var color: Color {
        switch self {
        case .ok:       return Theme.dim
        case .tight:    return Theme.heat(0.7)
        case .swapping: return Theme.heat(1)
        }
    }
    var label: String {
        switch self {
        case .ok:       return "OK"
        case .tight:    return "tight"
        case .swapping: return "swapping"
        }
    }
}

/// How a dashboard card hides itself. The dashboard sets one on each of its cards; anywhere else
/// (the Process Inspector) it is nil and the card has no Hide item.
struct CardHideAction: Sendable {
    let perform: @MainActor @Sendable () -> Void
}

extension EnvironmentValues {
    @Entry var cardHideAction: CardHideAction? = nil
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

struct Card<Content: View, Graph: View>: View {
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

    init(title: String, menuBarPin: Binding<Bool>? = nil, alert: Color? = nil,
         @ViewBuilder content: () -> Content,
         @ViewBuilder graph: () -> Graph) {
        self.title = title
        self.menuBarPin = menuBarPin
        self.alert = alert
        self.content = content()
        self.graph = graph()
    }

    var body: some View {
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
    init(title: String, menuBarPin: Binding<Bool>? = nil, alert: Color? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, menuBarPin: menuBarPin, alert: alert, content: content, graph: { EmptyView() })
    }
}

/// One series in a chart: the numbers and the colour that identifies them.
///
/// Several traces in ONE `Sparkline` are overlaid on a shared axis — which is what makes them
/// comparable. Stacking two `Sparkline`s in a `ZStack` (the retired idiom) gave each its own axis
/// and drew the gridlines twice.
struct Trace {
    let values: [Double]
    let color: Color

    init(_ values: [Double], _ color: Color) {
        self.values = values
        self.color = color
    }
}

/// The axis a chart is read on. This is a property of the DATA, not a per-call-site preference.
enum ChartAxis {
    /// 0…1. Utilisation series must not auto-scale: a flat 3 % line stretched to fill the chart
    /// reads as saturation, which is the opposite of what happened.
    case fraction
    /// 0…ceiling, for a series with a known maximum (memory against installed RAM).
    case ceiling(Double)
    /// The data's own min…max. Correct for rates — bytes/s has no ceiling to scale against, so
    /// there is nothing to normalise to and the shape is the whole message.
    case auto

    /// Bounds over EVERY trace, so overlaid series stay comparable.
    func bounds(_ traces: [Trace]) -> (lo: Double, hi: Double) {
        switch self {
        case .fraction:          return (0, 1)
        case .ceiling(let top):  return (0, max(top, .ulpOfOne))
        case .auto:
            // Gaps are excluded before min/max: NaN compares false against everything, so a
            // single gap can walk out of `min`/`max` as the bound and collapse the whole axis.
            let all = traces.flatMap(\.values).withoutGaps
            return (all.min() ?? 0, all.max() ?? 1)
        }
    }
}

/// Where a chart sits, which decides its size and decoration. Call sites choose a ROLE; they never
/// set fill / grid / height by hand, which is how the same primitive ended up with four ad-hoc
/// configurations (docs/design-system.md §5.3).
enum ChartRole {
    /// A card's background trend: fills the card's spare space below the rows (#24) and carries
    /// gridlines. Always read on a 0…1 axis — every trend series in the app is a utilisation
    /// fraction, so there is no axis choice to make here.
    case trend
    /// An inline trace in a row or dropdown: a fixed height from a `Layout.Meter` token, no
    /// gridlines (there is not enough height for them to be legible).
    case inline(height: CGFloat, axis: ChartAxis = .auto)
}

/// Line + area trend chart, kept only where bars cannot go: overlaid series, which bars could not
/// show without hiding each other, and the Inspector's memory. Every card, dropdown and Fleet chart
/// is bars in a `WellChart` or `MirroredWellChart`: one bar per sample, nothing drawn between ticks
/// that was not read (docs/design-system.md §5.3).
struct Sparkline: View {
    let traces: [Trace]
    let role: ChartRole

    /// Each trace is trimmed to `History.lineWindow`: a line stretches whatever it is given across
    /// its width, so it takes the last minute rather than the whole buffer bar charts draw from.
    init(_ traces: [Trace], role: ChartRole) {
        self.traces = traces.map { Trace(Array($0.values.suffix(MetricsEngine.History.lineWindow)), $0.color) }
        self.role = role
    }

    /// Single-series convenience — the common case.
    init(_ values: [Double], color: Color = Theme.accent, role: ChartRole) {
        self.init([Trace(values, color)], role: role)
    }

    private var axis: ChartAxis {
        switch role {
        case .trend:                   return .fraction
        case .inline(_, let axis):     return axis
        }
    }

    private var showsGrid: Bool {
        if case .trend = role { return true }
        return false
    }

    // Drawn as Shapes. Not Swift Charts: ~13 live sparklines rebuilt every tick made Charts'
    // mark/scale/plot view-graph the dominant energy cost (docs/energy-optimization.md FIX 1).
    // Not a Canvas either: a wide Canvas redrawn every tick piles up RenderBox timers (file header).
    var body: some View {
        let (lo, hi) = axis.bounds(traces)
        ZStack {
            // Dotted horizontal gridlines behind every trace (#24): 3 evenly-spaced interior lines,
            // drawn ONCE for the chart rather than once per series.
            if showsGrid {
                GuideLines(snapped: false)
                    .stroke(Theme.dim.opacity(0.40), style: StrokeStyle(lineWidth: 0.6, dash: [2, 3]))
            }
            ForEach(traces.indices, id: \.self) { t in
                let trace = traces[t]
                // Area quiet, line full: the fill is the large surface, the stroke is the mark.
                SparkTraceShape(values: trace.values, lo: lo, hi: hi, closed: true)
                    .fill(LinearGradient(colors: [Ink(trace.color).fill.color.opacity(0.26), .clear],
                                         startPoint: .top, endPoint: .bottom))
                SparkTraceShape(values: trace.values, lo: lo, hi: hi, closed: false)
                    .stroke(trace.color, style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
            }
        }
        .modifier(SparkSize(role: role))
        // Decorative trace: hide from accessibility (the numeric value is shown as text on the
        // card). Skips the per-tick SwiftUI accessibility-node recompute on every live sparkline.
        .accessibilityHidden(true)
    }
}

/// The indices of each unbroken run of measured values. A gap (`.nan`) is a tick that was not
/// measured (MetricDemand.swift), so every chart draws each run on its own and leaves the gap blank
/// instead of bridging it with a line that claims the value held.
private func finiteRuns(_ values: [Double]) -> [[Int]] {
    var runs: [[Int]] = []
    var run: [Int] = []
    for i in values.indices {
        if values[i].isFinite { run.append(i) }
        else if !run.isEmpty { runs.append(run); run = [] }
    }
    if !run.isEmpty { runs.append(run) }
    return runs
}

/// One Sparkline trace, stretched across the width on the shared `lo`…`hi` axis: its line
/// (`closed` false) or the area under it (`closed` true).
///
/// A gap (`.nan`) is a tick we did not measure, not a tick that read zero — see MetricDemand.swift.
/// It breaks the trace into runs, each its own subpath, so the chart shows blank where there is no
/// reading rather than drawing a straight line across the hole as though the value held. An area is
/// closed under its run's own span, so a gap leaves no fill either.
private struct SparkTraceShape: Shape {
    let values: [Double]
    let lo: Double
    let hi: Double
    let closed: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = values.count
        guard count > 1, rect.width > 0, rect.height > 0 else { return path }
        let span = hi - lo
        let flat = span <= .ulpOfOne          // degenerate/flat series → center (not floor)
        func x(_ i: Int) -> CGFloat { rect.minX + CGFloat(i) * rect.width / CGFloat(count - 1) }
        func point(_ i: Int) -> CGPoint {
            let norm = flat ? 0.5 : (values[i] - lo) / span
            return CGPoint(x: x(i), y: rect.minY + (1 - CGFloat(norm)) * rect.height)
        }
        for run in finiteRuns(values) where run.count > 1 {
            path.move(to: point(run[0]))
            for i in run.dropFirst() { path.addLine(to: point(i)) }
            if closed {
                path.addLine(to: CGPoint(x: x(run[run.count - 1]), y: rect.maxY))
                path.addLine(to: CGPoint(x: x(run[0]), y: rect.maxY))
                path.closeSubpath()
            }
        }
        return path
    }
}

/// Sizes a Sparkline from its role: `.trend` fills the card's spare area, `.inline` takes a fixed
/// height.
private struct SparkSize: ViewModifier {
    let role: ChartRole
    func body(content: Content) -> some View {
        switch role {
        case .trend:
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        case .inline(let height, _):
            content.frame(height: height)
        }
    }
}

/// Popover footer button styled to match the cards: rounded panel fill, hairline border,
/// monospaced label, uniform 28pt height, with hover + press feedback. `prominent` adds a
/// subtle accent tint + outline for the single primary action (Open Dashboard); the others
/// stay neutral so the hierarchy reads at a glance. Shared by the combined popover and each
/// per-metric dropdown so every menu-bar surface uses the same buttons.
struct PopoverButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        StyleBody(configuration: configuration, prominent: prominent)
    }

    private struct StyleBody: View {
        let configuration: Configuration
        let prominent: Bool
        @State private var hovering = false

        var body: some View {
            let pressed = configuration.isPressed
            configuration.label
                .font(Theme.font(.emphasis))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity)
                .frame(height: 28)
                .background(fill(pressed: pressed), in: RoundedRectangle(cornerRadius: Radius.control))
                .overlay(RoundedRectangle(cornerRadius: Radius.control).strokeBorder(stroke, lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: Radius.control))
                .onHover { hovering = $0 }
                .animation(.easeOut(duration: 0.12), value: hovering)
                .animation(.easeOut(duration: 0.12), value: pressed)
        }

        private func fill(pressed: Bool) -> Color {
            if prominent {
                return Theme.accent.opacity(pressed ? 0.34 : hovering ? 0.26 : 0.18)
            }
            return Color.white.opacity(pressed ? 0.14 : hovering ? 0.10 : 0.05)
        }

        private var stroke: Color {
            prominent ? Theme.accent.opacity(0.55) : Theme.border
        }
    }
}
