//
//  File:      BarChart.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Both apps' bar charts: one series in its own recessed well (WellChart), or two rates around one
//             baseline (MirroredWellChart). One bar is one sample, on a fixed pitch.
//  Notes:     ⚠️ Shapes, never a Canvas: a wide Canvas redrawn every tick leaves a RenderBox timer behind per
//             redraw (docs/energy-optimization.md §4c).
//             A gap (`.nan`) is a tick that was not measured and draws nothing; a measured zero draws one pixel.
//
import SwiftUI
import SiliconScopeFleet

/// Three evenly spaced horizontal guide lines across the rect, `snapped` to whole points or not.
public struct GuideLines: Shape {
    let snapped: Bool

    public init(snapped: Bool = true) { self.snapped = snapped }

    public func path(in rect: CGRect) -> Path {
        var g = Path()
        for k in 1...3 {
            var y = rect.height * CGFloat(k) / 4
            if snapped { y = y.rounded() }
            g.move(to: CGPoint(x: rect.minX, y: rect.minY + y))
            g.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + y))
        }
        return g
    }
}

/// The recessed box a well chart sits in: darker than the card, a hairline edge, and three faint
/// guide lines. It gives a chart a place of its own in the card, instead of floating on it.
/// Guides are left out of a well too short for them to read as anything but texture.
struct ChartWell<Content: View>: View {
    private let guides: Bool
    private let content: Content

    init(guides: Bool = true, @ViewBuilder content: () -> Content) {
        self.guides = guides; self.content = content()
    }

    var body: some View {
        content
            .background {
                if guides {
                    GeometryReader { geo in
                        if geo.size.height >= 30 {
                            GuideLines().stroke(Color.white.opacity(0.05), lineWidth: 0.5)
                        }
                    }
                }
            }
            .background(Theme.bg.opacity(0.7), in: RoundedRectangle(cornerRadius: Radius.swatch * 2))
            .overlay(RoundedRectangle(cornerRadius: Radius.swatch * 2).strokeBorder(Theme.border, lineWidth: 0.5))
            .clipShape(RoundedRectangle(cornerRadius: Radius.swatch * 2))
            .accessibilityHidden(true)
    }
}

/// A bar and the gap after it, in points. Fixed rather than stretched, so a wider chart shows more of
/// the past instead of fatter bars.
enum BarPitch {
    static var bar: CGFloat { UIScale.scaledMark(3) }
    static var gap: CGFloat { UIScale.scaledMark(1) }

    /// Bar width and pitch on the pixel grid, never under one pixel each.
    static func snapped(scale: CGFloat) -> (bar: CGFloat, pitch: CGFloat) {
        func snap(_ v: CGFloat) -> CGFloat { max((v * scale).rounded(), 1) / scale }
        let b = snap(bar)
        return (b, b + snap(gap))
    }

    /// How many samples a chart `width` points wide shows. Anything printed about the chart (its
    /// peak) must be taken over exactly these, not over the whole buffer.
    static func fitting(width: CGFloat, scale: CGFloat) -> Int {
        let (b, p) = snapped(scale: scale)
        return max(0, Int((width + p - b) / p))
    }
}

/// One series as dense bars, newest at the right edge, as many of the most recent samples as fit
/// the width. `side` says where they stand: on the bottom edge (`.full`), or on the middle line,
/// rising (`.upper`) or hanging (`.lower`) — the two halves of a mirrored chart.
///
/// One bar is one sample — nothing is drawn between ticks that was not read. A gap (`.nan`, a tick
/// that was not measured — MetricDemand.swift) draws nothing, while a measured value never draws
/// less than one pixel, so "measured zero" and "not measured" stay distinguishable.
/// Bars are snapped to the pixel grid (`scale` = the display's) so they stay crisp at any zoom.
struct BarSeriesShape: Shape {
    enum Side {
        case full, upper, lower

        /// One gradient over the side's whole extent, base to tip: a bar's top is as strong as its
        /// height has earned. Resolved against the chart's frame, as the bars are.
        func ink(_ color: Color) -> LinearGradient {
            let colors = [Ink(color).fill.color.opacity(0.35), color.opacity(0.95)]
            switch self {
            case .full:  return LinearGradient(colors: colors, startPoint: .bottom, endPoint: .top)
            case .upper: return LinearGradient(colors: colors, startPoint: .center, endPoint: .top)
            case .lower: return LinearGradient(colors: colors, startPoint: .center, endPoint: .bottom)
            }
        }
    }

    let values: [Double]
    let top: Double
    let side: Side
    let scale: CGFloat

    /// The middle line a mirrored chart's halves share, on whole points.
    static func midline(_ height: CGFloat) -> CGFloat { (height / 2).rounded() }

    func path(in rect: CGRect) -> Path {
        var bars = Path()
        let width = rect.width, height = rect.height
        guard top > 0, width > 0, height > 0, !values.isEmpty, scale > 0 else { return bars }
        // `baseline` is where bars stand; `extent` how far they may grow (negative = upward).
        let baseline: CGFloat, extent: CGFloat
        switch side {
        case .full:
            baseline = height; extent = -height
        case .upper:
            let mid = Self.midline(height); baseline = mid; extent = -(mid - 1)
        case .lower:
            let mid = Self.midline(height); baseline = mid; extent = height - mid - 1
        }
        func snap(_ v: CGFloat) -> CGFloat { (v * scale).rounded() / scale }
        let (bar, step) = BarPitch.snapped(scale: scale)
        let shown = values.suffix(BarPitch.fitting(width: width, scale: scale))
        let minHeight = 1 / scale
        for (k, v) in shown.reversed().enumerated() where v.isFinite {
            let x = snap(width - bar - CGFloat(k) * step)
            let h = max(minHeight, snap(CGFloat(min(1, max(0, v / top))) * abs(extent)))
            let y = extent < 0 ? baseline - h : baseline
            bars.addRect(CGRect(x: rect.minX + x, y: rect.minY + y, width: bar, height: h))
        }
        return bars
    }
}

/// The hairline a mirrored chart's halves meet on.
struct MidlineShape: Shape {
    func path(in rect: CGRect) -> Path {
        let y = rect.minY + BarSeriesShape.midline(rect.height)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: y)); p.addLine(to: CGPoint(x: rect.maxX, y: y))
        return p
    }
}

/// One series, filled, in its own well. A utilisation series reads on 0…1 (`ceiling` 1); a rate
/// passes nil and reads on 0…its own peak, which the chart then prints so the height means
/// something. The label and peak sit in their own strip at the top of the well, so a reading at
/// 100 % fills the plot without running under its own label.
public struct WellChart: View {
    let values: [Double]
    let color: Color
    let label: String?
    /// The current reading, printed at the right of the label strip. The newest bar already shows
    /// it as a height, so a chart with this needs no separate meter row above it.
    let value: String?
    /// The value under the label instead of across from it, for a well too narrow for both.
    let isStacked: Bool
    let valueRole: Theme.Role
    /// Fixed top of the axis, or nil to scale to the shown bars' own peak (and print it).
    let ceiling: Double?
    let format: (Double) -> String

    public init(values: [Double], color: Color, label: String? = nil, value: String? = nil, isStacked: Bool = false,
                valueRole: Theme.Role = .detail, ceiling: Double? = 1, format: @escaping (Double) -> String = { String(format: "%.0f", $0) }) {
        self.values = values; self.color = color; self.label = label; self.value = value
        self.isStacked = isStacked; self.valueRole = valueRole; self.ceiling = ceiling; self.format = format
    }

    @Environment(\.displayScale) private var displayScale

    public var body: some View {
        ChartWell {
            GeometryReader { geo in
                let shown = Array(values.suffix(BarPitch.fitting(width: geo.size.width, scale: displayScale)))
                let peak = shown.withoutGaps.max() ?? 0
                let top = ceiling ?? peak
                VStack(spacing: 0) {
                    if label != nil || value != nil || ceiling == nil {
                        HStack(spacing: Space.tight) {
                            if isStacked {
                                VStack(alignment: .leading, spacing: 0) { labelText; valueText }
                                    .fixedSize(horizontal: false, vertical: true)   // shrinks for width only
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                labelText
                                Spacer(minLength: 0)
                                valueText
                            }
                            if ceiling == nil, peak > 0 {
                                Text(format(peak)).font(Theme.font(.caption)).foregroundStyle(Theme.faint)
                            }
                        }
                        .lineLimit(1)
                        .padding(.leading, Space.tight)
                        .padding(.trailing, isStacked ? 0 : Space.tight)   // a narrow well needs the width
                        .padding(.top, Space.hair)
                    }
                    BarSeriesShape(values: shown, top: top, side: .full, scale: displayScale)
                        .fill(BarSeriesShape.Side.full.ink(color))
                }
            }
        }
    }

    @ViewBuilder private var labelText: some View {
        if let label {
            Text(label).font(Theme.font(.caption, .strong)).foregroundStyle(color)
                .minimumScaleFactor(0.8)
        }
    }

    @ViewBuilder private var valueText: some View {
        if let value {
            Text(value).font(Theme.font(valueRole)).foregroundStyle(Theme.text)
                .minimumScaleFactor(0.7).layoutPriority(1)
        }
    }
}

/// Two rates around one baseline: `up` rises above it, `down` hangs below, each on 0…its own peak.
/// Upload and download differ by orders of magnitude, so a shared axis would flatten one of them;
/// separate axes stay honest because each peak is printed, on a line above the well rather than
/// over the data.
public struct MirroredWellChart: View {
    let up: [Double]
    let down: [Double]
    let upColor: Color
    let downColor: Color
    let format: (Double) -> String

    public init(up: [Double], down: [Double], upColor: Color, downColor: Color,
                format: @escaping (Double) -> String = formatRate) {
        self.up = up; self.down = down; self.upColor = upColor; self.downColor = downColor; self.format = format
    }

    @Environment(\.displayScale) private var displayScale

    public var body: some View {
        GeometryReader { geo in
            // The well spans the full width, so this is the bar count it draws.
            let n = BarPitch.fitting(width: geo.size.width, scale: displayScale)
            let upShown = Array(up.suffix(n)), downShown = Array(down.suffix(n))
            let upPeak = upShown.withoutGaps.max() ?? 0
            let downPeak = downShown.withoutGaps.max() ?? 0
            VStack(alignment: .leading, spacing: Space.hair) {
                HStack(spacing: Space.tight) {
                    Text("peak").foregroundStyle(Theme.faint)
                    Text("↑ " + format(upPeak)).foregroundStyle(upColor.opacity(0.85))
                    Text("↓ " + format(downPeak)).foregroundStyle(downColor.opacity(0.85))
                }
                .font(Theme.font(.caption))
                .lineLimit(1).minimumScaleFactor(0.65)   // a phone's tile is narrow, and a cut-off peak is no peak
                ChartWell(guides: false) {
                    ZStack {
                        MidlineShape().stroke(Color.white.opacity(0.10), lineWidth: 1 / displayScale)
                        BarSeriesShape(values: upShown, top: upPeak, side: .upper, scale: displayScale)
                            .fill(BarSeriesShape.Side.upper.ink(upColor))
                        BarSeriesShape(values: downShown, top: downPeak, side: .lower, scale: displayScale)
                            .fill(BarSeriesShape.Side.lower.ink(downColor))
                    }
                }
            }
        }
    }
}
