//
//  File:      FillingRows.swift
//  Created:   2026-12-22
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A vertical stack that hands the height left over in its viewport to the rows that can
//             use it, so a tall window grows the charts and the process list instead of leaving a
//             blank band under the cards (#96).
//  Notes:     Every row is first measured at its natural height and is never given less, so content
//             taller than the viewport overflows into the enclosing ScrollView exactly as a VStack
//             would — a card cannot be squeezed into its neighbour (#23/#25). Only the surplus is
//             shared, in proportion to each row's `fillsSpareHeight` weight; a row without one keeps
//             its natural height. `viewportHeight` is in points, and excludes any outer padding.
//
import SwiftUI

@available(iOS 16, *)
public struct FillingRows: SwiftUI.Layout {   // qualified: the Mac app has its own `Layout` token enum
    let viewportHeight: CGFloat
    let spacing: CGFloat

    public init(viewportHeight: CGFloat, spacing: CGFloat) {
        self.viewportHeight = viewportHeight; self.spacing = spacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let heights = rowHeights(width: width, subviews: subviews).map(\.height)
        return CGSize(width: width, height: heights.reduce(0, +) + gaps(subviews.count))
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for (row, size) in zip(subviews, rowHeights(width: bounds.width, subviews: subviews)) {
            // A row that got no surplus is proposed no height, which is what a VStack in a
            // ScrollView proposes: it lays out at its natural size.
            row.place(at: CGPoint(x: bounds.midX, y: y), anchor: .top,
                      proposal: ProposedViewSize(width: bounds.width, height: size.grown ? size.height : nil))
            y += size.height + spacing
        }
    }

    private func gaps(_ count: Int) -> CGFloat { spacing * CGFloat(max(0, count - 1)) }

    private func rowHeights(width: CGFloat, subviews: Subviews) -> [(height: CGFloat, grown: Bool)] {
        let natural = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        let weights = subviews.map { $0[SpareHeightWeight.self] }
        let totalWeight = weights.reduce(0, +)
        let spare = viewportHeight - natural.reduce(0, +) - gaps(subviews.count)
        guard spare > 0, totalWeight > 0 else { return natural.map { ($0, false) } }
        // Whole points, rounded down: the sum can never pass the viewport and start a scroll.
        return zip(natural, weights).map { height, weight in
            (height + (spare * weight / totalWeight).rounded(.down), weight > 0)
        }
    }
}

@available(iOS 16, *)
private struct SpareHeightWeight: LayoutValueKey {
    static let defaultValue: CGFloat = 0
}

@available(iOS 16, *)
public extension View {
    /// This row's share of the height `FillingRows` has left over, relative to the other rows'.
    func fillsSpareHeight(_ weight: CGFloat) -> some View {
        layoutValue(key: SpareHeightWeight.self, value: weight)
    }

    /// Rests at `height`, never goes below it, and takes any more it is offered.
    func growing(from height: CGFloat) -> some View {
        frame(minHeight: height, idealHeight: height, maxHeight: .infinity)
    }
}
