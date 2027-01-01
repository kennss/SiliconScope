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
    var onArrange: (([Item]) -> Void)? = nil   // nil → the tiles stay where they are
    @ViewBuilder let tile: (Item, CGSize) -> Tile

    private static var gap: CGFloat { 8 }
    private static var leastHeight: CGFloat { 112 }

    var body: some View {
        GeometryReader { geo in
            let slots = self.slots(in: geo.size)
            let height = slots.last?.maxY ?? 0
            // One list, each tile put in its slot: in rows of their own, a tile that changes rows would be a new one.
            let grid = Arranging(items, slots: { _ in slots }, onArrange: onArrange, tile: tile) { items in
                ZStack(alignment: .topLeading) {
                    ForEach(Array(zip(items, slots)), id: \.0.id) { item, slot in
                        tile(item, slot.size)
                            .frame(width: slot.width, height: slot.height)
                            .arranged(item.id)
                            .offset(x: slot.minX, y: slot.minY)
                    }
                }
                .frame(width: geo.size.width, height: height, alignment: .topLeading)
            }
            if height > geo.size.height + 0.5 { ScrollView { grid } } else { grid }
        }
    }

    /// Where each tile goes: rows that fill the height, but no lower than can be read.
    private func slots(in size: CGSize) -> [CGRect] {
        let columns = self.columns(in: size)
        let rows = (items.count + columns - 1) / columns
        let height = max((size.height - Self.gap * CGFloat(rows - 1)) / CGFloat(max(rows, 1)), Self.leastHeight)
        return items.indices.map { i in
            // A short last row shares the width among the tiles it has.
            let inRow = CGFloat(min(columns, items.count - i / columns * columns))
            let width = (size.width - Self.gap * (inRow - 1)) / inRow
            return CGRect(x: (width + Self.gap) * CGFloat(i % columns), y: (height + Self.gap) * CGFloat(i / columns),
                          width: width, height: height)
        }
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
