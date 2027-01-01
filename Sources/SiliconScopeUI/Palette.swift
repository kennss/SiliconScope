//
//  File:      Palette.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The colours both apps draw with, by meaning: what a series is, how something is doing, the
//             surfaces, and the two mappings that turn a reading into a colour (a temperature, a machine's
//             status).
//  Notes:     Moved out of the Mac app's Theme.swift on 2027-01-01 so the iPhone app uses the same ones.
//             `Ink.ns` is the AppKit face, for the menu-bar glyphs, and exists on macOS only. Type, spacing
//             and layout stay in each app: a phone and a Mac window don't share those.
//
import SwiftUI
import SiliconScopeFleet

/// One colour, defined once, usable from both toolkits.
///
/// The menu-bar glyphs are AppKit (`NSImage`/`NSColor`) and everything else is SwiftUI, so every
/// colour used to exist twice — as a `Color` literal in a view and an `NSColor` literal in a glyph.
/// They drifted: the memory composition bar was blue/**teal**/violet on the dashboard and
/// blue/**red**/violet in the dropdown, and red means "critical" everywhere else in the app.
public struct Ink: Sendable {
    public let r, g, b: Double
    /// Opacity. The palette's own colours are solid; free memory is a tenth of white over the card.
    public let a: Double
    public init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) { (self.r, self.g, self.b, self.a) = (r, g, b, a) }

    /// Recovers the components of a `Color` so a primitive can quieten whatever it was handed.
    /// Needed because the atoms (`Bar`, `StackedBar`, `Sparkline`) receive colours, not tokens —
    /// the area rule has to apply wherever the colour came from, not only to palette members.
    public init(_ color: Color) {
        #if os(macOS)
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? NSColor(color)
        (r, g, b, a) = (Double(ns.redComponent), Double(ns.greenComponent), Double(ns.blueComponent), Double(ns.alphaComponent))
        #else
        var (cr, cg, cb, ca): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        UIColor(color).getRed(&cr, green: &cg, blue: &cb, alpha: &ca)   // sRGB components
        (r, g, b, a) = (Double(cr), Double(cg), Double(cb), Double(ca))
        #endif
    }
    public var color: Color { Color(red: r, green: g, blue: b, opacity: a) }
    #if os(macOS)
    public var ns: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: a) }
    #endif

    /// The same colour, quieter — for LARGE areas.
    ///
    /// ⚠️ **Volume is a function of area.** A 1 pt line can be vivid; a 300 × 5 pt block of the
    /// same colour cannot, and a chart's area fill is larger still. btop gets away with saturated
    /// colour because a terminal draws thin glyphs; our bars are solid. Applying one intensity to
    /// both is what made the dashboard read as a toy — nine hues all shouting at the same volume,
    /// so nothing was emphasis.
    ///
    /// Derived, not hand-picked: one rule, so a new colour cannot forget to have a quiet form.
    public var fill: Ink {
        let (h, sat, bri) = Ink.hsb(r, g, b)
        let quiet = Ink.fromHSB(h, sat * 0.62, bri * 0.86)
        return Ink(quiet.r, quiet.g, quiet.b, a)
    }

    // Pure arithmetic — no colour-space objects. `fill` is read on the 1 Hz path.
    private static func hsb(_ r: Double, _ g: Double, _ b: Double) -> (Double, Double, Double) {
        let hi = max(r, g, b), lo = min(r, g, b), d = hi - lo
        var h = 0.0
        if d > 0 {
            if hi == r      { h = (g - b) / d + (g < b ? 6 : 0) }
            else if hi == g { h = (b - r) / d + 2 }
            else            { h = (r - g) / d + 4 }
            h /= 6
        }
        return (h, hi > 0 ? d / hi : 0, hi)
    }

    private static func fromHSB(_ h: Double, _ s: Double, _ v: Double) -> Ink {
        if s <= 0 { return Ink(v, v, v) }
        let i = Int(h * 6), f = h * 6 - Double(i)
        let p = v * (1 - s), q = v * (1 - s * f), t = v * (1 - s * (1 - f))
        switch i % 6 {
        case 0:  return Ink(v, t, p)
        case 1:  return Ink(q, v, p)
        case 2:  return Ink(p, v, t)
        case 3:  return Ink(p, q, v)
        case 4:  return Ink(t, p, v)
        default: return Ink(v, p, q)
        }
    }
}

/// The app's colours, by MEANING. Nothing outside this enum may declare one.
///
/// The census that prompted it found **26 distinct literals**, of which 5 pairs differed by 2–8 %
/// while meaning different things (three greens: GPU, "temperature fine", "charging"; two oranges
/// 3 % apart both meaning upload) and one hue carried four unrelated meanings. That is not "too
/// colourful" — it is the absence of a palette, which is the one token group the design-system
/// pass never defined (§3 did type, §3.2 space, §3.4 layout, §5.4 encoding — never the hues).
///
/// **Rules**
/// 1. One hue per subsystem. The most constrained surface sets the size of the set: the combined
///    "SS" glyph shows six series side by side, so six must be distinguishable at 18 pt.
/// 2. A composition is ONE hue in steps, never a rainbow — the parts belong to one quantity.
/// 3. State colours are reserved. No identity colour may sit in the state family, because a green
///    that also means "GPU" cannot mean "fine".
public enum Palette {

    // MARK: Identity — what a series IS

    // ⚠️ Tuned for VOLUME as well as hue. The first set averaged 77 % saturation at 64 % lightness
    // — seven of nine above 66 % — which is a palette where every colour shouts equally and none
    // is emphasis. These average 54 %, with a deliberately wider spread so some are quieter than
    // others. Hue (meaning) is unchanged except `memory`; only intensity moved.

    /// Efficiency cores. Yellower than `media` so the two ambers separate at glyph size.
    public static let eCPU      = Ink(0.84, 0.66, 0.32)   // 39°  s62 l57
    /// Performance cores, and the CPU subsystem generally.
    public static let pCPU      = Ink(0.33, 0.55, 0.87)   // 215° s68 l60
    public static let gpu       = Ink(0.35, 0.75, 0.49)   // 141° s44 l55
    /// GPU-resident memory. Sky, between the GPU's green and the CPU's blue.
    public static let vram      = Ink(0.30, 0.65, 0.82)   // 199° s57 l56
    public static let ane       = Ink(0.60, 0.42, 0.82)   // 267° s52 l62 — was s96 l76, a neon
    /// Main memory as a subsystem — its trend, its sensor group, its composition ramp.
    ///
    /// ⚠️ Mauve at 320°, not pink at 334°. The bubblegum tone was chosen from the combined glyph,
    /// where memory is a 6 px sliver; blown up to a dashboard bar and a four-row legend it was the
    /// most childish thing on screen. 320° also keeps a **40° margin from `State.critical`** — a
    /// dusty rose any nearer to red would read as an alert.
    public static let memory    = Ink(0.72, 0.40, 0.61)   // 320° s36 l56
    /// Memory bandwidth: a rate THROUGH memory, so it is its own colour rather than a step of
    /// `memory` — the combined glyph shows both at once.
    public static let bandwidth = Ink(0.30, 0.73, 0.76)   // 184° s48 l53

    /// Inbound flow: download, disk read.
    public static let flowIn    = Ink(0.30, 0.70, 0.58)   // 162° s40 l50
    /// Outbound flow and throughput: upload, disk write — and the Media Engine, which is
    /// throughput too. One orange, one meaning, instead of two that differed by 3 %.
    public static let flowOut   = Ink(0.86, 0.54, 0.26)   // 28°  s68 l56

    // MARK: Composition — one quantity, subdivided

    /// Memory composition, darkest (least reclaimable) to lightest. Rule 2: three steps of
    /// `memory`, not three unrelated identities, so the bar reads as 64 GB divided rather than as
    /// four things that happen to be adjacent.
    public enum Memory {
        public static let wired      = Ink(0.54, 0.22, 0.43)   // 320° l38
        public static let active     = Ink(0.72, 0.40, 0.61)   // 320° l56 — the memory hue itself
        public static let compressed = Ink(0.81, 0.69, 0.77)   // 320° l75
        /// Free space is an absence — neutral, never a hue.
        public static var free: Color { Color.white.opacity(0.10) }
    }

    // MARK: State — how something IS DOING

    /// Reserved family. Rule 3: nothing above may land here.
    public enum State {
        /// **Not green.** "Everything is fine" is the default condition of a monitor, so painting
        /// it green fills the screen with colour that carries no information — and it made green
        /// mean GPU, memory-active, charging and "fine" at once. Neutral here means amber and red
        /// are the only colours that ever ask for attention.
        public static let calm     = Ink(0.52, 0.55, 0.60)
        public static let warn     = Ink(0.87, 0.66, 0.28)
        public static let critical = Ink(0.88, 0.37, 0.37)
        /// The one place "good" is worth saying out loud: charging. Muted, and kept away from
        /// `gpu` green.
        public static let good     = Ink(0.36, 0.72, 0.48)
    }

    // MARK: Surface — what everything is drawn on

    public enum Surface {
        public static let bg     = Color(red: 0.051, green: 0.055, blue: 0.067)
        public static let panel  = Color(red: 0.086, green: 0.094, blue: 0.110)
        public static let border = Color.white.opacity(0.065)
        public static let text   = Color(red: 0.90, green: 0.91, blue: 0.93)
        public static let dim    = Color(red: 0.48, green: 0.51, blue: 0.57)
        public static let faint  = Color(red: 0.34, green: 0.37, blue: 0.42)
        public static let accent = Color(red: 0.36, green: 0.62, blue: 0.98)
    }

    /// A 0…1 load → the state ramp, for a quantity whose fullness is itself the reading (a disk).
    public static func heat(fraction: Double) -> Color {
        switch fraction {
        case ..<0.55: return State.calm.color
        case ..<0.82: return State.warn.color
        default:      return State.critical.color
        }
    }

    /// Temperature → the state ramp, on the silicon's own scale (`ThermalLimits`).
    ///
    /// ⚠️ Not a share of a reference temperature: `celsius / 100` put the amber band at **55 °C**.
    /// An Apple-Silicon die idles in the 40s and works comfortably into the 70s, so a perfectly
    /// healthy Mac showed every sensor in warning colour — which was invisible while "calm" was
    /// also a colour, and obvious the moment it became neutral.
    public static func heat(celsius: Double) -> Color {
        switch celsius {
        case ..<ThermalLimits.warnCelsius:     return State.calm.color
        case ..<ThermalLimits.criticalCelsius: return State.warn.color
        default:                               return State.critical.color
        }
    }
}

public extension FleetStatus {
    /// The status dot, in every list of machines.
    var color: Color {
        switch self {
        case .connecting:                      return .gray
        case .live:                            return .green
        case .pairingRequired:                 return .orange
        case .noResponse, .certificateChanged: return .red
        }
    }
}
