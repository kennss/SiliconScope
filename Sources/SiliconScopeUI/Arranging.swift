//
//  File:      Arranging.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Holding a tile of a grid and moving it to another place among its kind. The tile gets a little smaller and stays under
//             the finger, its place is left empty, the others make room as it passes over them, and it goes into its place when let go.
//  Notes:     Not the system's drag and drop (onDrag): that shrinks the tile to a thumbnail and leaves the tile itself in the grid.
//             Nor can a tile have a context menu: that opens on holding too.
//             The tile under the finger is a second one drawn over the grid, with the same live readings, while its own is hidden:
//             the grid moves its tiles in an animation, which the one under the finger must not take part in.
//             iOS only. On the Mac, and without `onArrange`, the grid is drawn as it is.
//
import SwiftUI

/// Around the grid, inside its scroll view.
public struct Arranging<Item: Identifiable, Tile: View, Grid: View>: View {
    let items: [Item]
    let slots: (CGSize) -> [CGRect]
    let onArrange: (([Item]) -> Void)?
    let tile: (Item, CGSize) -> Tile
    let grid: ([Item]) -> Grid

    /// `slots`: where each place is in a grid of this size. They are told and not measured, because a tile on its way to
    /// another place measures as being somewhere between. `onArrange` gets the items in their new order when the tile is
    /// let go: until then the order is the grid's alone, as anything else that follows it (the pages of a pager) could
    /// replace the grid in mid-drag. `tile` makes what `grid` puts in its places, each marked `arranged`.
    public init(_ items: [Item], slots: @escaping (CGSize) -> [CGRect], onArrange: (([Item]) -> Void)?,
                @ViewBuilder tile: @escaping (Item, CGSize) -> Tile, @ViewBuilder grid: @escaping ([Item]) -> Grid) {
        self.items = items; self.slots = slots; self.onArrange = onArrange; self.tile = tile; self.grid = grid
    }

    public var body: some View {
        #if os(iOS)
        if let onArrange {
            Arranger(items: items, slots: slots, onArrange: onArrange, tile: tile, grid: grid)
        } else {
            grid(items)
        }
        #else
        grid(items)
        #endif
    }
}

public extension View {
    /// For each of the grid's tiles, under its item's id.
    func arranged(_ id: some Hashable) -> some View { modifier(Arranged(id: id)) }
}

private struct Arrangement {
    let lifted: AnyHashable?
    let step: (AnyHashable, Int) -> Void
}

private extension EnvironmentValues {
    @Entry var arrangement: Arrangement? = nil
}

private struct Arranged: ViewModifier {
    let id: AnyHashable
    @Environment(\.arrangement) private var arrangement

    func body(content: Content) -> some View {
        if let arrangement {
            content
                .opacity(arrangement.lifted == id ? 0 : 1)
                // Moving it, for someone who uses the device by ear.
                .accessibilityAction(named: "Move earlier") { arrangement.step(id, -1) }
                .accessibilityAction(named: "Move later") { arrangement.step(id, 1) }
        } else {
            content
        }
    }
}

#if os(iOS)
private struct Arranger<Item: Identifiable, Tile: View, Grid: View>: View {
    let items: [Item]
    let slots: (CGSize) -> [CGRect]
    let onArrange: ([Item]) -> Void
    let tile: (Item, CGSize) -> Tile
    let grid: ([Item]) -> Grid
    @State private var lifted: Lifted?

    private struct Lifted {
        let id: Item.ID
        let time = Date()      // tells one lift from the next
        let grip: CGSize       // from the finger to the tile's centre
        var order: [Item.ID]
        var size: CGSize
        var centre: CGPoint
        var isHeld = false     // smaller, and under the finger
    }

    private static var settling: TimeInterval { 0.2 }

    /// The items as they are now, in the order the finger has made.
    private var shown: [Item] {
        guard let lifted else { return items }
        return lifted.order.compactMap { id in items.first { $0.id == id } } + items.filter { !lifted.order.contains($0.id) }
    }

    var body: some View {
        grid(shown)
            .environment(\.arrangement, Arrangement(lifted: lifted.map { AnyHashable($0.id) }, step: step))
            .overlay(
                GeometryReader { geo in
                    let slots = self.slots(geo.size)
                    Holding(isOnTile: { point in slots.contains { $0.contains(point) } },
                            began: { lift(at: $0, slots) }, moved: { move(to: $0, slots) }, ended: { settle(slots) })
                        .allowsHitTesting(false)
                    if let lifted, let item = items.first(where: { $0.id == lifted.id }) {
                        tile(item, lifted.size)
                            .frame(width: lifted.size.width, height: lifted.size.height)
                            .background(RoundedRectangle(cornerRadius: Radius.card).fill(Theme.bg).shadow(color: .black.opacity(0.6), radius: 12, y: 4))
                            .scaleEffect(lifted.isHeld ? 0.95 : 1)
                            .animation(.easeOut(duration: Self.settling), value: lifted.isHeld)
                            .position(lifted.centre)
                            .animation(lifted.isHeld ? nil : .easeOut(duration: Self.settling), value: lifted.centre)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            )
    }

    private func lift(at finger: CGPoint, _ slots: [CGRect]) {
        let items = shown   // the one before may not have settled yet
        guard let place = slots.firstIndex(where: { $0.contains(finger) }), items.indices.contains(place) else { return }
        let centre = CGPoint(x: slots[place].midX, y: slots[place].midY)
        lifted = Lifted(id: items[place].id, grip: CGSize(width: centre.x - finger.x, height: centre.y - finger.y),
                        order: items.map(\.id), size: slots[place].size, centre: centre)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        DispatchQueue.main.async { lifted?.isHeld = true }   // once it is drawn, so it is seen getting smaller
    }

    private func move(to finger: CGPoint, _ slots: [CGRect]) {
        guard var now = lifted else { return }
        now.isHeld = true
        now.centre = CGPoint(x: finger.x + now.grip.width, y: finger.y + now.grip.height)
        lifted = now
        // The place its centre is over becomes its own.
        var order = shown.map(\.id)
        guard let from = order.firstIndex(of: now.id), let to = slots.firstIndex(where: { $0.contains(now.centre) }),
              from != to, order.indices.contains(to) else { return }
        order.insert(order.remove(at: from), at: to)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { lifted?.order = order }
    }

    private func settle(_ slots: [CGRect]) {
        guard var now = lifted else { return }
        if let place = shown.firstIndex(where: { $0.id == now.id }), slots.indices.contains(place) {
            now.centre = CGPoint(x: slots[place].midX, y: slots[place].midY)
            now.size = slots[place].size
        }
        now.isHeld = false
        lifted = now
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.settling) {
            guard lifted?.time == now.time else { return }
            if shown.map(\.id) != items.map(\.id) { onArrange(shown) }
            lifted = nil
        }
    }

    private func step(_ id: AnyHashable, by places: Int) {
        guard let from = items.firstIndex(where: { AnyHashable($0.id) == id }), items.indices.contains(from + places) else { return }
        var order = items
        order.insert(order.remove(at: from), at: from + places)
        withAnimation { onArrange(order) }
    }
}

/// Holding, then moving, over the whole of this view, which itself takes no touches. UIKit's recognizer, because SwiftUI's
/// can't call off what else the touch could still be: the tile's tap, the scrolling, the turning of a page.
private struct Holding: UIViewRepresentable {
    let isOnTile: (CGPoint) -> Bool
    let began: (CGPoint) -> Void
    let moved: (CGPoint) -> Void
    let ended: () -> Void

    func makeUIView(context: Context) -> HoldingView { HoldingView() }
    func updateUIView(_ view: HoldingView, context: Context) { view.holding = self }
    static func dismantleUIView(_ view: HoldingView, coordinator: ()) { view.detach() }
}

private final class HoldingView: UIView, UIGestureRecognizerDelegate {
    var holding: Holding?
    private let hold = UILongPressGestureRecognizer()
    private weak var touch: UITouch?
    private var scrolling: CADisplayLink?

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        hold.addTarget(self, action: #selector(held))
        hold.delegate = self
    }

    required init?(coder: NSCoder) { nil }

    /// The touches go to the views below, so the recognizer is on one that holds them all: the screen's.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        detach()
        guard window != nil else { return }
        let screen = sequence(first: self as UIResponder, next: \.next).lazy.compactMap { $0 as? UIViewController }.first
        screen?.view.addGestureRecognizer(hold)
    }

    func detach() {
        stopScrolling()
        hold.view?.removeGestureRecognizer(hold)
    }

    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        let point = recognizer.location(in: self)
        return bounds.contains(point) && holding?.isOnTile(point) == true
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        self.touch = touch
        // A hidden view takes no touches, but this recognizer is on another. A pager keeps the pages it has replaced,
        // hidden and with an old list.
        return !sequence(first: self as UIView, next: \.superview).contains { $0.isHidden || $0.alpha == 0 }
    }

    /// A tile's button begins with the touch and would end this one before its time.
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        !(other is UIPanGestureRecognizer)
    }

    private func callOffOthers() {
        guard let screen = hold.view else { return }
        for other in touch?.gestureRecognizers ?? [] where other !== hold && other.view?.isDescendant(of: screen) == true {
            other.isEnabled = false   // cancels it
            other.isEnabled = true
        }
    }

    @objc private func held() {
        switch hold.state {
        case .began:
            callOffOthers()
            holding?.began(hold.location(in: self))
        case .changed:
            holding?.moved(hold.location(in: self))
            if scrolling == nil {
                scrolling = CADisplayLink(target: self, selector: #selector(scroll))
                scrolling?.add(to: .main, forMode: .common)
            }
        default:
            stopScrolling()
            holding?.ended()
        }
    }

    private func stopScrolling() {
        scrolling?.invalidate()   // it keeps this view alive until then
        scrolling = nil
    }

    /// Near the edge of a grid longer than the screen, bring on the rest, faster the nearer.
    @objc private func scroll(_ link: CADisplayLink) {
        let parents = sequence(first: self as UIView, next: \.superview).lazy.compactMap { $0 as? UIScrollView }
        guard let view = parents.first(where: { $0.contentSize.height > $0.bounds.height }) else { return }
        let edge: CGFloat = 60, fastest: CGFloat = 600   // pt, pt/s
        let seen = view.bounds.inset(by: view.adjustedContentInset)
        let y = hold.location(in: view).y
        let push = y < seen.minY + edge ? y - (seen.minY + edge) : max(y - (seen.maxY - edge), 0)
        let least = -view.adjustedContentInset.top
        let most = max(view.contentSize.height + view.adjustedContentInset.bottom - view.bounds.height, least)
        let pace = max(-1, min(push / edge, 1)) * fastest * CGFloat(link.targetTimestamp - link.timestamp)
        let to = max(least, min(view.contentOffset.y + pace, most))
        guard to != view.contentOffset.y else { return }
        view.contentOffset.y = to
        holding?.moved(hold.location(in: self))
    }
}
#endif
