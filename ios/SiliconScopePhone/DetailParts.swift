//
//  File:      DetailParts.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the detail cards need beside the design it shares with the Mac app (SiliconScopeUI): a card that
//             takes its own height, two sections side by side where there is room, and a list that opens.
//  Notes:     Charts cover what the app has seen since it opened, at most 6 minutes, one bar per answer.
//
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

/// The Mac app's card, as tall as its content. `alert` outlines it, for a reading that wants attention.
struct Card<Content: View>: View {
    private let title: String
    private let alert: Color?
    private let content: Content

    init(_ title: String, alert: Color? = nil, @ViewBuilder content: () -> Content) {
        self.title = title; self.alert = alert; self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.tight) {
            CardTitle(title).accessibilityAddTraits(.isHeader)
            content
        }
        .padding(.vertical, Space.tight)
        .cardSurface(alert: alert)
    }
}

/// A labelled bar chart, at the height it has in the Mac app's dropdowns unless given another; nil fills
/// the space it is offered.
struct Well: View {
    let label: String
    /// The reading, unless a row beside the chart already says it.
    var value: String? = nil
    let color: Color
    let values: [Double]
    var height: CGFloat? = Sizes.Meter.wellDropdown
    var isStacked = false
    var valueRole = Theme.Role.detail

    var body: some View {
        WellChart(values: values, color: color, label: label, value: value, isStacked: isStacked, valueRole: valueRole)
            .frame(height: height)
            // The chart hides itself from VoiceOver, and here it carries the reading.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(value ?? "")
            .accessibilityHidden(value == nil)
    }
}

/// The two halves of a card that holds two subjects: side by side, as on the Mac, when the phone is on
/// its side, and one above the other when it is upright.
struct TwoSections<First: View, Second: View>: View {
    @ViewBuilder let first: First
    @ViewBuilder let second: Second
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        if height == .compact {
            HStack(alignment: .top, spacing: Space.section) {
                first.frame(maxWidth: .infinity, alignment: .topLeading)
                Divider().overlay(Theme.border)
                second.frame(maxWidth: .infinity, alignment: .topLeading)
            }
        } else {
            VStack(alignment: .leading, spacing: Space.card) {
                first
                Divider().overlay(Theme.border)
                second
            }
        }
    }
}

/// The first few rows of a list, and the rest on request: the page itself scrolls, so a long list
/// inside it would push everything below out of reach.
struct ExpandingList<Item, Row: View>: View {
    let items: [Item]
    let shown: Int
    /// The button that opens it, given how many rows there are in all.
    var openLabel: (Int) -> String = { "Show all \($0)" }
    @ViewBuilder let row: (Item) -> Row
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.row) {
            ForEach(Array(items.prefix(isOpen ? items.count : shown).enumerated()), id: \.offset) { row($0.element) }
            if items.count > shown {
                Button { isOpen.toggle() } label: {
                    Text(isOpen ? "Show less" : openLabel(items.count))
                        .font(Theme.font(.body)).foregroundColor(Theme.accent)
                        .padding(.vertical, Space.tight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A row of a list: a name with its readings, and a quieter line under it.
struct NamedRow: View {
    let name: String
    var value: String = ""
    var detail: String? = nil
    var flag: String? = nil
    var nameColor: Color = Theme.text

    var body: some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            HStack(alignment: .firstTextBaseline) {
                Text(name).foregroundColor(nameColor).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: Space.row)
                Text(value).foregroundColor(Theme.text).fixedSize()
            }
            .font(Theme.font(.body))
            if detail != nil || flag != nil {
                HStack(alignment: .firstTextBaseline) {
                    if let detail { Text(detail).foregroundColor(Theme.dim).lineLimit(1) }
                    Spacer(minLength: Space.row)
                    if let flag { Text(flag).foregroundColor(Palette.State.warn.color).fixedSize() }
                }
                .font(Theme.font(.caption))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A quiet line: that a list is empty, or why something isn't shown.
struct Note: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(Theme.font(.detail)).foregroundColor(Theme.dim) }
}

extension Palette {
    /// A temperature as text: plain until it is worth a second look.
    static func text(celsius: Double) -> Color {
        celsius >= ThermalLimits.warnCelsius ? heat(celsius: celsius) : Surface.text
    }
}
