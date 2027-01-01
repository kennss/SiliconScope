//
//  File:      Atoms.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The pieces every card of both apps is made of: the card's title and surface, a section label, a meter,
//             a composition bar with its legend, and a label with its reading.
//  Notes:     The Mac app's `Card` adds what only a Mac card has (a menu-bar pin, a Hide item, a graph that fills its
//             row) around `CardTitle` and `cardSurface`.
//
import SwiftUI

/// A card's name.
public struct CardTitle: View {
    let title: String

    public init(_ title: String) { self.title = title }

    public var body: some View {
        // Neutral, one step brighter than a footnote — NOT the accent.
        //
        // §5.1's fix was "accent at reduced opacity", and it worked in isolation: it
        // separated a card's name from its smallest print. But once the palette gave blue
        // a meaning (the CPU subsystem), eight blue headers competed with the data for the
        // one hue that says "CPU". Colour belongs to the readings; a title earns its rank
        // from weight, tracking and brightness, which is what `dim` over `faint` gives it.
        Text(title.uppercased())
            .font(Theme.labelFont(.sectionMajor))
            .tracking(Theme.tracking(.sectionMajor))
            .foregroundStyle(Theme.dim)
    }
}

/// A section's name inside a card that holds two (MEMORY / BANDWIDTH).
public struct SectionLabel: View {
    let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        Text(text.uppercased())
            .font(Theme.labelFont(.sectionMinor))
            .tracking(Theme.tracking(.sectionMinor))
            .foregroundStyle(Theme.faint)
    }
}

public extension View {
    /// The surface a card is drawn on.
    ///
    /// In a warning state (`alert`) the border is tinted (amber = elevated, red = critical) so the user
    /// can see AT A GLANCE which metric is under pressure — not just a global banner (#18).
    func cardSurface(alert: Color? = nil) -> some View {
        padding(.horizontal, Space.card)
            .padding(.vertical, Space.tight)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: Radius.card))
            .overlay(RoundedRectangle(cornerRadius: Radius.card)
                .strokeBorder(alert ?? Theme.border, lineWidth: alert == nil ? 1 : 1.5))
            // Clip last so the chart's area gradient respects the rounded corners.
            .clipShape(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// A thin labelled progress bar (0...1).
public struct Bar: View {
    /// What the bar's COLOUR means.
    ///
    /// ⚠️ A `Bar` must not change encoding based on whether an argument was passed. The retired
    /// `color ?? Theme.heat(value)` fall-through meant 2 of 9 call sites silently read as a state
    /// ramp while the other 7 read as identity — the same visual grammar carrying two meanings,
    /// decided by an omission (docs/design-system.md §5.4).
    public enum Encoding {
        /// The colour names WHAT this is (E-cores amber, GPU green, ANE purple). The reading is
        /// the bar's length; the colour is a label and never moves.
        case identity(Color)
        /// The colour IS the reading, on `Theme.heat`'s green→amber→red ramp. Correct only where
        /// the metric has no identity colour of its own — disk fullness is the one such bar.
        ///
        /// State is derived from the bar's own `value`: every call site in the app fills and
        /// colours from the same number. A bar whose length and state diverge (a usage bar tinted
        /// by pressure) would need `.state(of:)`; none exists, so it is not modelled.
        case state
    }

    let label: String
    let value: Double
    let detail: String
    let encoding: Encoding

    public init(label: String, value: Double, detail: String, encoding: Encoding) {
        self.label = label; self.value = value; self.detail = detail; self.encoding = encoding
    }

    /// Volume by area: the filled capsule is one of the largest colour surfaces on the dashboard,
    /// so it takes the quiet form of its identity. The row's VALUE beside it keeps the full tone —
    /// a thin mark can be vivid where a block cannot.
    private var fillColor: Color {
        switch encoding {
        case .identity(let color): return Ink(color).fill.color
        case .state:               return Theme.heat(value)   // already a muted ramp
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            // Label recedes, reading leads — the same row grammar `KV` and `LegendRow` already
            // use. `Bar` was the outlier: its label was BIGGER (11 vs 10.5) and brighter than the
            // number beside it, so every card asked you to read the caption first (§5.2).
            //
            // The two sizes are SWAPPED rather than both raised to `.body`: the row's total width
            // demand is unchanged, which matters because the Disk column's detail ("free 1.61 TB /
            // 4.00 TB") wraps to two lines the moment the row asks for more room.
            //
            // No row at all without words: the bar alone, under a number that says it already.
            if !label.isEmpty || !detail.isEmpty {
                HStack(spacing: Space.row) {
                    Text(label)
                        .font(Theme.font(.detail))
                        .foregroundStyle(Theme.dim)
                    Spacer()
                    Text(detail)
                        .font(Theme.font(.body))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        // Shrink, don't truncate: the Disk column's "2.39 / 4.00 TB" lost its total to
                        // an ellipsis at the narrower window widths. A number that has been cut short
                        // is worse than a slightly smaller one — it reads as a different number.
                        .minimumScaleFactor(0.8)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.06))
                    Capsule().fill(fillColor)
                        .frame(width: max(2, geo.size.width * min(1, max(0, value))))
                }
            }
            .frame(height: 5)
        }
    }
}

/// A composition bar: adjacent colored segments (e.g. memory Wired/Active/Compressed/Free).
public struct StackedBar: View {
    let segments: [(fraction: Double, color: Color)]
    let height: CGFloat

    public init(segments: [(fraction: Double, color: Color)], height: CGFloat = 8) {
        self.segments = segments; self.height = height
    }

    public var body: some View {
        GeometryReader { geo in
            HStack(spacing: Space.none) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    // Quiet form — this bar spans the card. Its legend swatches keep the full tone,
                    // which is what lets an 8 pt square still identify its segment.
                    Ink(segment.color).fill.color
                        .frame(width: max(0, geo.size.width * min(1, segment.fraction)))
                }
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: height / 2))
    }
}

/// Small colored dot + label + value, for stacked-bar legends.
public struct LegendRow: View {
    let color: Color
    let key: String
    let value: String

    public init(color: Color, key: String, value: String) { self.color = color; self.key = key; self.value = value }

    public var body: some View {
        HStack(spacing: Space.row) {
            RoundedRectangle(cornerRadius: Radius.swatch).fill(color).frame(width: Sizes.Dot.swatch, height: Sizes.Dot.swatch)
            // "Compressed" wrapped onto a second line in the Memory column, making that one legend
            // row taller than its siblings and breaking the list's rhythm. Row text shrinks; it
            // never wraps and never truncates.
            Text(key).font(Theme.font(.body)).foregroundStyle(Theme.dim)
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: Space.tight)
            Text(value).font(Theme.font(.body)).foregroundStyle(Theme.text)
                .lineLimit(1).minimumScaleFactor(0.85)
                .layoutPriority(1)   // the reading keeps its size; the label gives way first
        }
    }
}

/// A label and its reading.
public struct KV: View {
    let key: String
    let value: String
    let valueColor: Color

    public init(key: String, value: String, valueColor: Color = Theme.text) {
        self.key = key; self.value = value; self.valueColor = valueColor
    }

    public var body: some View {
        HStack {
            Text(key).font(Theme.font(.body)).foregroundStyle(Theme.dim)
                .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: Space.tight)
            Text(value).font(Theme.font(.body)).foregroundStyle(valueColor)
                .lineLimit(1).minimumScaleFactor(0.85)
                .layoutPriority(1)
        }
    }
}
