//
//  File:      DesignTokens.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The design's vocabulary for both apps: the Theme colours and state ramp, type roles, zoom, spacing,
//             radii, icon sizes, and the dimensions of charts, dots and table columns (docs/design-system.md).
//  Notes:     Moved here from the Mac app's Theme.swift, which keeps what only a Mac has (windows, menu-bar
//             glyphs). Its `Layout` names these sizes beside its own (`Layout` alone is SwiftUI's).
//             Theme.heat(fraction) maps 0...1 load to neutral/amber/red. Sizes.hairline must never be scaled.
//
import SwiftUI
#if os(iOS)
import UIKit
#endif

public enum Theme {
    public static let bg     = Palette.Surface.bg
    public static let panel  = Palette.Surface.panel
    public static let border = Palette.Surface.border
    public static let text   = Palette.Surface.text
    public static let dim    = Palette.Surface.dim
    public static let faint  = Palette.Surface.faint
    public static let accent = Palette.Surface.accent

    /// Reference temperature in °C at which the heat ramp reads fully hot. Apple publishes no
    /// thermal limit for these dies, so this is the app's own reference — named here so every
    /// temperature colour and the Sensors trend axis agree instead of each carrying a literal.
    public static let hotCelsius: Double = 100

    /// Load → the state ramp. SiliconScope carries colour in exactly THREE channels, and this ramp
    /// is legitimate in each — but only when chosen, never as a fallback for an omitted argument
    /// (docs/design-system.md §5.4):
    ///
    /// - **fill** — a meter's filled length (`Bar(encoding: .state)`, the memory-pressure strip).
    ///   Only where the metric has no identity colour, or where the state *is* the identity.
    /// - **border** — a card's edge (`Card(alert:)`). Reserved for a condition that must be
    ///   findable at a glance across the whole dashboard, which is why it is not used for values.
    /// - **text** — a value's foreground (process CPU %, sensor temperature, low battery). Often
    ///   the only channel available: a 5 pt capsule cannot carry a legible border, and the 18 pt
    ///   menu-bar glyph's badge slot is already spent on charge state.
    ///
    /// ⚠️ The low band is **neutral, not green** — see `Palette.State.calm`.
    ///
    /// ⚠️ Do NOT feed a temperature through this by dividing by `hotCelsius`: see `heat(celsius:)`.
    public static func heat(_ fraction: Double) -> Color { Palette.heat(fraction: fraction) }
}

extension Theme {
    /// Temperature → the state ramp, on the silicon's own scale: see `Palette.heat(celsius:)`.
    ///
    /// `hotCelsius` stays what it is: the axis a temperature TREND is drawn against (headroom),
    /// which is a different question from when to raise the colour.
    public static func heat(celsius: Double) -> Color { Palette.heat(celsius: celsius) }
}

// MARK: - UI scale

/// App zoom and layout density — the only scale axis the Mac app exposes. The iPhone app takes the
/// size of its text from the device's own setting instead (`current`).
///
/// **Why not Dynamic Type** (decision D1, docs/design-system.md §3.5): macOS "Larger Text" is an
/// unbounded input, and this layout is already at its margin — the dense Memory column can exceed
/// its fixed row height under some macOS text metrics (#25, a re-run of #23). A user who enlarged
/// system text would re-trigger that overflow having never touched a SiliconScope setting. Owning
/// the range keeps it clamped and testable.
///
/// **Why the store rather than an EnvironmentKey**: an environment value injected at the window
/// root reaches exactly one of the app's eleven SwiftUI surfaces. The eight menu-bar dropdowns are
/// each a separate `NSHostingController` root (`MetricBarController.makeEntry`) and Settings is a
/// sibling `Scene`, so neither inherits it — and those hosting controllers are created once and
/// never re-made, so anything captured at construction would be stale forever. Every root reads
/// `@AppStorage(UIScale.zoomKey)` itself to invalidate, and the tokens read the store.
public enum UIScale {
    public static let zoomKey = "ui.zoom"
    public static let densityKey = "ui.density"

    /// Allowed zoom steps.
    ///
    /// Floor is 0.9, not 0.85: `.caption` (9 pt) × 0.85 = 7.65 pt monospaced, and the 7 pt
    /// disclosure chevron would fall to 5.95 pt. Ceiling is **provisional** — the real limit is
    /// whatever `Layout.Row.dense` is measured to survive (docs/design-system.md §7 Q1).
    public static let steps: [CGFloat] = [0.9, 1.0, 1.15, 1.3]

    public static func registerDefaults() {
        UserDefaults.standard.register(defaults: [zoomKey: 1.0, densityKey: Density.standard.rawValue])
    }

    /// Current zoom. Read from the store on every access rather than cached: `UserDefaults.standard`
    /// is an in-memory dictionary after first use, so this is ~100 ns, and reading live means there
    /// is no observer to keep in sync and no window where a token returns a stale scale.
    public static var current: CGFloat {
        #if os(macOS)
        let v = CGFloat(UserDefaults.standard.double(forKey: zoomKey))
        guard v > 0 else { return 1 }
        return min(max(v, steps.first ?? 0.9), steps.last ?? 1.3)
        #else
        // The roles are sized for a Mac's dense panel (11 pt rows). They start larger here, and follow the
        // device's text size within what a page's rows can hold.
        return base * textSize
        #endif
    }

    #if os(iOS)
    private static var textSize: CGFloat { min(max(UIFontMetrics.default.scaledValue(for: 100) / 100, 0.85), 1.5) }

    /// How much larger than a Mac's the roles are on the screen showing. Set by the app's root view before it draws
    /// one, and read only while drawing: both on the main thread.
    nonisolated(unsafe) public static var base: CGFloat = tiles

    /// Tiles to read from a distance: an 11 pt row is 15 pt.
    public static let tiles: CGFloat = 1.35

    /// The Mac's dashboard in a window this high: an 11 pt row is 12.5 pt where the four rows of cards then fit, and
    /// less, down to the Mac's own size, where they would not. Measured: they and the line above them take 725 pt
    /// at the Mac's size and 5.5 more for each percent above it. In steps, as each one draws the page anew.
    public static func dashboard(height: CGFloat) -> CGFloat {
        let fitting = 1 + (height - 725) / 550
        return min(1.15, max(1, (fitting * 20).rounded(.down) / 20))
    }

    /// The narrowest a dashboard's two columns stay readable: the Mac window's least width, at the text's size.
    public static func dashboardMinWidth(height: CGFloat) -> CGFloat { 640 * dashboard(height: height) * textSize }
    #endif

    /// The scale of the charts' bars. Marks, not text: the phone keeps them at their own size, so a
    /// chart there holds as much of the past as its width allows.
    public static var mark: CGFloat {
        #if os(macOS)
        return current
        #else
        return 1
        #endif
    }

    public static var density: Density {
        Density(rawValue: UserDefaults.standard.string(forKey: densityKey) ?? "") ?? .standard
    }

    /// Menu-bar glyph scale, capped independently of `current`. macOS fixes the menu-bar height,
    /// so a glyph can only grow WIDER — and Part B (#27) will put more items in the bar, where
    /// width is the scarce resource on a notched Mac.
    public static var glyph: CGFloat { min(current, 1.15) }

    /// Moves zoom one step up (+1) or down (-1). Returns the new value.
    @discardableResult
    public static func step(_ direction: Int) -> CGFloat {
        let now = current
        let i = steps.firstIndex(where: { abs($0 - now) < 0.001 }) ?? steps.firstIndex(of: 1.0) ?? 1
        let next = steps[min(max(i + direction, 0), steps.count - 1)]
        UserDefaults.standard.set(Double(next), forKey: zoomKey)
        return next
    }

    public static func reset() { UserDefaults.standard.set(1.0, forKey: zoomKey) }

    /// Scales a dimension, rounded to a half point so hairlines and 1 pt borders stay crisp.
    public static func scaled(_ value: CGFloat) -> CGFloat { (value * current * 2).rounded() / 2 }
    static func scaledMark(_ value: CGFloat) -> CGFloat { (value * mark * 2).rounded() / 2 }
}

/// Layout density. Affects SPACING only, never type — "smaller text" (zoom) and "tighter layout"
/// (density) are different wishes, and conflating them into one slider is why a single control
/// feels wrong. Matches iStat Menus' standard/compact menu-bar spacing split.
public enum Density: String, CaseIterable {
    case standard, compact
    public var factor: CGFloat { self == .compact ? 0.75 : 1 }
    public var label: String { self == .compact ? "Compact" : "Standard" }
}

// MARK: - Type tokens

extension Theme {

    /// Semantic type roles. Size, weight and tracking are properties of the ROLE — never of the
    /// call site. Phase 1 of the design-system pass (docs/design-system.md §3.1).
    ///
    /// Roles are assigned by MEANING, not by current size. Of the 15 sites at 9.5 pt today only
    /// one is a card title; the rest are footnotes and SF Symbols. Migrating "everything 9.5 pt →
    /// .sectionMajor" would put semibold + 1.5 tracking on an IP address. Phase 2 assigns each
    /// site by what it *is*.
    ///
    /// ⚠️ SF Symbol point sizes are NOT typography — use `Icon.*` for those.
    public enum Role {
        /// Card titles — the dashboard's top-level section label.
        case sectionMajor
        /// Sub-headers *inside* a card (MEMORY / BANDWIDTH) and table headers. Must stay visually
        /// distinct from `.sectionMajor`: the two are vertically adjacent in the same card
        /// (MemoryBandwidthCard, NetworkDiskCard), so collapsing them flattens a working
        /// two-level hierarchy.
        case sectionMinor
        /// Dropdown section headers — accent-coloured and centered (`MenuSectionHeader`).
        case sectionMenu
        /// Footnotes, axis labels, explanatory text.
        case caption
        /// Secondary value on a row.
        case detail
        /// Default row label and value.
        case body
        /// Buttons and promoted values.
        case emphasis
        /// The single headline number on a card.
        case headline
    }

    /// Weight axis, orthogonal to `Role`. Real usage is ~13 sizes × 4 weights and weight is NOT a
    /// function of size — `MenuKV` distinguishes label from value by weight alone at the same
    /// 11 pt. A single-axis scale that baked one weight per size would erase that everywhere.
    ///
    /// Section roles carry their own fixed weight and ignore this axis.
    public enum Emphasis { case plain, strong }

    /// The font for a role.
    ///
    /// Deliberately a pure function returning `Font`, not a custom `ViewModifier`: the dashboard's
    /// dominant energy cost is re-evaluating its body every tick (docs/energy-optimization.md §1),
    /// and a `.ssFont()` modifier would add a `ModifiedContent` node plus an environment edge at
    /// each of ~150 call sites. `.font(...)` is primitive and costs nothing extra.
    ///
    /// Phase 3 makes `size(_:)` a function of `ui.zoom`; because call sites name a role rather
    /// than a number, that change lands in this file alone.
    public static func font(_ role: Role, _ emphasis: Emphasis = .plain) -> Font {
        .system(size: size(role), weight: weight(role, emphasis), design: .monospaced)
    }

    /// Same role, proportional face — for text that is a NAME rather than a reading.
    ///
    /// Monospace is here to hold columns still: a value that changes every tick must not shift the
    /// glyphs beside it. A card title sits in no column, so its monospacing buys nothing and costs
    /// letter shapes — SF Mono's `G` is a `C` plus a short bar, and at 9.5pt dim that was enough to
    /// make the CPU and GPU cards hard to tell apart at a glance (#36).
    public static func labelFont(_ role: Role, _ emphasis: Emphasis = .plain) -> Font {
        .system(size: size(role), weight: weight(role, emphasis))
    }

    /// A Mac text style (caption 10, caption2 10 medium, callout 12, title3 15) in the monospaced face. The server page and the
    /// Fleet tiles were drawn with the styles themselves, which follow neither the Mac app's zoom nor the iPad's
    /// scale, and are a different size on an iPad.
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: UIScale.scaled(size), weight: weight, design: .monospaced)
    }

    /// Letter spacing for a role, 0 where it has none. Applied at the call site with SwiftUI's
    /// primitive `.tracking()`, for the same reason `font(_:_:)` is not a ViewModifier.
    public static func tracking(_ role: Role) -> CGFloat {
        switch role {
        case .sectionMajor: return 1.5
        case .sectionMinor: return 1.2
        case .sectionMenu:  return 1.0
        default:            return 0
        }
    }

    /// Scaled point size for a role.
    ///
    /// Clamped to a per-role floor rather than scaling freely: at the 0.9 step a role already at
    /// 9 pt lands on 8.1 pt monospaced, which is past legibility on a dense panel. The clamp binds
    /// only at the smallest step, so it never fights zooming *up*.
    private static func size(_ role: Role) -> CGFloat {
        let base = baseSize(role)
        return max((base * UIScale.current * 2).rounded() / 2, floorSize(role))
    }

    private static func baseSize(_ role: Role) -> CGFloat {
        switch role {
        case .sectionMajor: return 9.5
        case .sectionMinor: return 9
        case .sectionMenu:  return 10
        case .caption:      return 9
        case .detail:       return 10.5
        case .body:         return 11
        case .emphasis:     return 12
        case .headline:     return 14
        }
    }

    /// Smallest point size a role may render at, whatever the zoom.
    private static func floorSize(_ role: Role) -> CGFloat {
        switch role {
        case .sectionMajor, .sectionMinor, .sectionMenu, .caption: return 8.5
        case .detail, .body:                                       return 9.5
        case .emphasis, .headline:                                 return 11
        }
    }

    private static func weight(_ role: Role, _ emphasis: Emphasis) -> Font.Weight {
        switch role {
        // Section roles are always heavy; the emphasis axis does not apply.
        case .sectionMajor, .sectionMinor: return .semibold
        case .sectionMenu:                 return .bold
        case .caption:   return emphasis == .strong ? .semibold : .regular
        case .detail:    return emphasis == .strong ? .medium   : .regular
        case .body:      return emphasis == .strong ? .medium   : .regular
        // `.emphasis` is a SIZE step whose modal weight is already medium (12 pt: 6 medium,
        // 3 semibold, 2 regular), so `.plain` is medium here rather than regular.
        case .emphasis:  return emphasis == .strong ? .semibold : .medium
        // Every current headline-sized site is bold; `.strong` preserves them exactly in phase 2.
        case .headline:  return emphasis == .strong ? .bold     : .semibold
        }
    }
}

// MARK: - Space, radius and icon tokens

/// Stack spacing and padding, tuned to the MODAL value of each cluster so the common case does
/// not move. (An earlier draft used round numbers and picked `card = 9`, a value that occurs zero
/// times in the codebase — `spacing: 8` occurs 16 times.)
///
/// Applied in phase 2, which is a declared normalisation rather than a no-op: collapsing the 16
/// padding and 14 spacing literals onto these seven tokens moves some sites by 1–4 pt. Values with
/// documented intent are pinned instead of collapsed (see `cardGraphGap`).
///
/// Phase 3: every token below is scaled by `ui.zoom` AND by `ui.density`. Density touches spacing
/// only — see `Density`.
public enum Space {
    /// Required exactly-zero — `StackedBar` and `MenuStackedBar` depend on segments touching.
    /// Never scaled: zero times anything is still zero, but stating it keeps the intent explicit.
    public static let none: CGFloat = 0
    // Row gap inside a card. Was 2; tightened to 1 — at 2 the rows of a dense card read as a list
    // of separate things rather than as one instrument panel, which is the look this app is for.
    public static var hair: CGFloat    { s(1) }   // ×16
    public static var tight: CGFloat   { s(4) }   // ×12
    public static var row: CGFloat     { s(6) }   // ×35 — dominant
    public static var card: CGFloat    { s(8) }   // ×16
    public static var section: CGFloat { s(12) }  // ×7
    public static var page: CGFloat    { s(20) }  // ×3
    /// Gap between a `Card`'s last row and its fill-graph. Pinned, not collapsed into `section`:
    /// the value is documented as "~one Bar tall" (#24), so it tracks the Bar atom's height
    /// rather than the spacing scale.
    public static var cardGraphGap: CGFloat { s(14) }

    private static func s(_ v: CGFloat) -> CGFloat {
        (v * UIScale.current * UIScale.density.factor * 2).rounded() / 2
    }
}

/// Corner radii. Three surface sizes, not seven arbitrary values.
public enum Radius {
    /// Buttons, text fields and other controls (`PopoverButtonStyle`).
    public static var control: CGFloat { UIScale.scaled(7) }
    /// Inset panels and badges *inside* a card — the warning banner, Inspector badges, Linux
    /// metric blocks, Fleet tiles. The modal radius in the codebase (5 sites at 8).
    public static var panel: CGFloat { UIScale.scaled(8) }
    /// Cards — the dashboard's top-level surface.
    public static var card: CGFloat { UIScale.scaled(9) }
    /// Legend swatches. Deliberately NOT `height / 2` — these are 8×8 and 9×9 squares with a
    /// softened corner; a pill rule would render them as circles and change the legend's look.
    public static var swatch: CGFloat { UIScale.scaled(2) }
    /// Capsules — meters and tracks, where fully rounded is the intent. Takes an ALREADY-SCALED
    /// height, so it must not scale again.
    public static func pill(_ height: CGFloat) -> CGFloat { height / 2 }
}

/// SF Symbol point sizes. Separate from `Theme.Role` because a symbol is not text: it has no
/// weight/tracking axis and does not belong in the type scale.
public enum Icon {
    /// Disclosure chevrons. Floored at 7 pt — below that a chevron reads as a smudge.
    public static var micro: CGFloat { max(UIScale.scaled(7), 7) }
    public static var small: CGFloat { UIScale.scaled(9) }
    public static var medium: CGFloat { UIScale.scaled(10) }
    public static var large: CGFloat { UIScale.scaled(11) }
    /// Empty-state / error symbols that carry a whole view (Fleet pairing prompts). The only
    /// icon size that is a focal point rather than an adornment.
    public static var hero: CGFloat { UIScale.scaled(26) }
}

/// Fixed dimensions both apps use, named by ROLE rather than by value. The Mac app's `Layout`
/// adds its window sizes.
///
/// ⚠️ The fixed-height vs minHeight distinction in `Row` is SEMANTIC, not incidental. Each row
/// documents which it must be and why; collapsing them into "just row heights" is exactly how
/// #23/#25/#16 were introduced.
public enum Sizes {
    /// Text-bearing column widths. These are the sites that TRUNCATE to "…" under zoom, so they
    /// must scale — or, better, become intrinsic. The process table is slated to move to `Grid`
    /// + `.gridColumnAlignment` in phase 2, which removes the first three entirely.
    public enum Column {
        /// Five digits in the caption face: a PID is an identifier, so it is quiet and narrow and
        /// the NAME column gets the width.
        public static var processPID: CGFloat { UIScale.scaled(44) }
        public static var processCPU: CGFloat { UIScale.scaled(54) }
        /// "10.8 GB" / "356 MB" — sized to `formatProcessMemory`, not to raw megabytes.
        public static var processMemory: CGFloat { UIScale.scaled(64) }
        /// Engine/state label in the AI cockpit rows.
        public static var stateLabel: CGFloat { UIScale.scaled(42) }
        /// Menu-bar dropdown trend rows: label column + right-aligned value column.
        public static var trendLabel: CGFloat { UIScale.scaled(28) }
        public static var trendValue: CGFloat { UIScale.scaled(56) }
        /// CPU dropdown frequency readout.
        public static var frequency: CGFloat { UIScale.scaled(64) }
        /// Sensors dropdown: temperature value and fan RPM.
        public static var sensorValue: CGFloat { UIScale.scaled(44) }
        public static var fanValue: CGFloat { UIScale.scaled(70) }
        /// Inline meter track beside a sensor / fan reading in the dropdowns.
        public static var sensorBar: CGFloat { UIScale.scaled(60) }
        /// Port field in the Add Machine sheet.
        public static var portField: CGFloat { UIScale.scaled(90) }
    }

    /// Meter and chart heights.
    public enum Meter {
        /// `Bar`'s capsule track — the app's default meter.
        public static var bar: CGFloat { UIScale.scaled(5) }
        /// Memory composition strip under the headline figure.
        public static var strip: CGFloat { UIScale.scaled(4) }
        /// Battery fill in the dropdown.
        public static var battery: CGFloat { UIScale.scaled(7) }
        /// `MenuStackedBar` in dropdowns.
        public static var stacked: CGFloat { UIScale.scaled(9) }
        /// Inline sparkline beside a value.
        public static var sparkline: CGFloat { UIScale.scaled(26) }
        /// Trace inside a compact list row in the combined popover.
        public static var sparklineListRow: CGFloat { UIScale.scaled(15) }
        /// A labelled well sharing a card column with other rows (the Bandwidth bars and the
        /// memory trend, stacked as a pair): the label strip plus a plot about 18 pt tall.
        public static var wellCompact: CGFloat { UIScale.scaled(34) }
        /// The least height of a Sensors group's bar well: the narrow layout, or a card
        /// scrolling past an opened group.
        public static var wellLeast: CGFloat { UIScale.scaled(14) }
        /// A labelled well chart in a dropdown: the label strip plus a plot about 32 pt tall —
        /// taller than a card's, because in a popover the chart is the panel's main content.
        public static var wellDropdown: CGFloat { UIScale.scaled(46) }
        /// A mirrored rate chart (↑ above, ↓ below one baseline) with its peak line: the height
        /// the two stacked rate traces it replaced took, plus room for both halves to read.
        public static var mirrored: CGFloat { UIScale.scaled(66) }
    }

    /// Status dots and legend swatches.
    public enum Dot {
        public static var status: CGFloat { UIScale.scaled(7) }
        public static var verdict: CGFloat { UIScale.scaled(8) }
        public static var swatch: CGFloat { UIScale.scaled(8) }
        public static var menuSwatch: CGFloat { UIScale.scaled(9) }
        public static var linux: CGFloat { UIScale.scaled(6) }
    }

    /// Dashboard grid row heights (`DashboardView`). On the dashboard these are resting heights:
    /// a window with height to spare grows its rows from here (`FillingRows`), never below.
    public enum Row {
        /// AI cockpit pair — **minHeight**. Content-driven, both cards are short.
        public static var aiCockpit: CGFloat { UIScale.scaled(108) }
        /// SensorsCard in the narrow/remote variant — **minHeight**.
        public static var sensorsNarrow: CGFloat { UIScale.scaled(120) }
        /// CPU + Accelerator — **explicit height, not content-driven**. Both cards carry a fill-graph that absorbs
        /// content changes by shrinking/growing, so the card size stays put (#24).
        public static var graphed: CGFloat { UIScale.scaled(166) }
        /// CPU + Accelerator — about 80 % of `graphed`: the readings live in the wells' label
        /// strips, so there are no meter rows above the charts.
        public static var wells: CGFloat { UIScale.scaled(132) }
        /// Memory/Bandwidth and Network/Disk — **minHeight, never a fixed height**. These cards
        /// are graphless (trends live inside the sections), and the dense Memory column's
        /// intrinsic height (~188 pt) can exceed a fixed 176 by a few points under some macOS
        /// versions' text metrics, spilling into the neighbouring card (#25, a re-run of #23).
        /// Growing to fit makes the overflow structurally impossible.
        /// **This is the row that bounds the zoom ceiling** (docs/design-system.md §7 Q1).
        public static var dense: CGFloat { UIScale.scaled(176) }
        /// Sensors + Processes — **explicit height**. ProcessCard scrolls its list internally, so it
        /// needs a bounded height; a bare minHeight lets the whole list expand and balloons the window.
        public static var scrolling: CGFloat { UIScale.scaled(196) }
    }

    /// Controls.
    public enum Control {
        /// `PopoverButtonStyle` — uniform button height across every menu-bar surface.
        public static var buttonHeight: CGFloat { UIScale.scaled(28) }
        /// Fleet overview tile minimum.
        public static var tileMinHeight: CGFloat { UIScale.scaled(26) }
        /// Disclosure chevron / leading icon slots.
        public static var chevronWidth: CGFloat { UIScale.scaled(16) }
        public static var iconWidth: CGFloat { UIScale.scaled(15) }
    }

    /// A one-point separator rule.
    /// ⚠️ **Never scales.** A hairline multiplied by `ui.zoom` stops being a hairline and starts
    /// being a border; it stays 1 pt at every zoom level.
    public static let hairline: CGFloat = 1
}
