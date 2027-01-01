//
//  File:      TileGrid.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Lays tiles out to fill the screen, upright or on its side, and the parts tiles are made of.
//  Notes:     A phone on a stand is read from across a desk, so the numbers take their size from the tile, not from
//             the phone's text size. Only when tiles would become too low to read does the grid scroll.
//
import SwiftUI
import SiliconScopeUI

/// `isWide`: each tile holds things side by side (a machine with two gauges), so an upright phone gives it
/// the whole width for as long as the tiles stay tall enough.
struct TileGrid<Item: Identifiable, Tile: View>: View {
    let items: [Item]
    let isWide: Bool
    @ViewBuilder let tile: (Item, CGSize) -> Tile

    private static var gap: CGFloat { 8 }
    private static var leastHeight: CGFloat { 112 }

    var body: some View {
        GeometryReader { geo in
            let columns = self.columns(in: geo.size)
            let rows = stride(from: 0, to: items.count, by: columns).map { Row(items: Array(items[$0..<min($0 + columns, items.count)])) }
            let share = (geo.size.height - Self.gap * CGFloat(rows.count - 1)) / CGFloat(max(rows.count, 1))
            let height = max(share, Self.leastHeight)
            let grid = VStack(spacing: Self.gap) {
                ForEach(rows) { row in
                    HStack(spacing: Self.gap) {
                        // A short last row shares the width among the tiles it has.
                        let width = (geo.size.width - Self.gap * CGFloat(row.items.count - 1)) / CGFloat(row.items.count)
                        ForEach(row.items) { item in
                            tile(item, CGSize(width: width, height: height)).frame(width: width, height: height)
                        }
                    }
                }
            }
            if height > share { ScrollView { grid } } else { grid }
        }
    }

    private struct Row: Identifiable {
        let items: [Item]
        var id: Item.ID { items[0].id }
    }

    private func columns(in size: CGSize) -> Int {
        let n = items.count
        if size.width > size.height { return n == 4 ? 2 : min(max(n, 1), 3) }
        return n <= (isWide ? 5 : 3) ? 1 : 2
    }
}

/// A gauge's number with its unit, as large as its tile allows.
struct BigNumber: View {
    let value: String
    let unit: String
    let size: CGFloat
    var color: Color = Theme.text

    var body: some View {
        // Signs follow the number; a word stands apart.
        (Text(value).font(.system(size: size, weight: .semibold, design: .monospaced)).foregroundColor(color)
            + Text(["", "%", "°C"].contains(unit) ? unit : " " + unit)
                .font(.system(size: size * 0.5, weight: .medium, design: .monospaced)).foregroundColor(Theme.dim))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .fixedSize(horizontal: false, vertical: true)   // shrinks for width only, so a row of tiles lines up
    }
}
