//
//  File:      AllDay.swift
//  Created:   2027-01-02
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What "Keep screen on" brings for a device that stands on a desk all day. An OLED display keeps a mark of a picture that
//             stays on it, the sooner the brighter it is. So the page moves a few points once a minute, the system's bars, which an app
//             can neither move nor darken, are hidden, and a screen nobody touches is darkened.
//  Notes:     The screen is darkened by a shade over the picture, not by the brightness setting, which is the user's: on an OLED
//             display it is less light whatever brightness is set or chosen by itself. Same rules as the Android app's AllDay.kt.
//
import Combine
import SwiftUI

@MainActor
final class AllDay: ObservableObject {
    /// "Keep screen on" is on.
    @Published var isOn = false { didSet { if isOn != oldValue { restart() } } }
    /// Nobody has touched the screen for a while.
    @Published private(set) var isDim = false
    /// How far the page is from its place.
    @Published private(set) var shift = CGSize.zero

    private static let dimAfter: UInt64 = 180_000_000_000   // ns
    private static let moveEvery: UInt64 = 60_000_000_000   // ns
    /// Around the centre.
    private static let places: [CGSize] = [(0, 0), (4, 0), (4, 4), (0, 4), (-4, 4), (-4, 0), (-4, -4), (0, -4), (4, -4)]
        .map { CGSize(width: $0.0, height: $0.1) }

    private var moving: Task<Void, Never>?
    private var waiting: Task<Void, Never>?
    private var signs: AnyCancellable?

    init() {
        // The keyboard is not in the app's window: typing doesn't touch that.
        signs = NotificationCenter.default.publisher(for: UITextField.textDidChangeNotification)
            .merge(with: NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification))
            .sink { [weak self] _ in self?.touched() }
    }

    func touched() {
        if isDim { isDim = false }
        waiting?.cancel()
        guard isOn else { return }
        waiting = Task { [weak self] in
            guard (try? await Task.sleep(nanoseconds: Self.dimAfter)) != nil else { return }
            self?.isDim = true
        }
    }

    private func restart() {
        touched()
        moving?.cancel()
        shift = .zero
        guard isOn else { return }
        moving = Task { [weak self] in
            var step = 0
            while (try? await Task.sleep(nanoseconds: Self.moveEvery)) != nil {
                step += 1
                self?.shift = Self.places[step % Self.places.count]
            }
        }
    }
}

extension View {
    /// Once, for the window: notices touches, and darkens everything in it, sheets too, when there are none.
    func darkened(by allDay: AllDay) -> some View {
        background(Shade(isDim: allDay.isDim, touched: allDay.touched).allowsHitTesting(false).accessibilityHidden(true))
    }

    /// The bars are gone for as long as the screen is kept on, and not only while it is dark: an iPad's page is higher
    /// without them, and would jump at every touch. A sheet needs this too.
    @ViewBuilder func systemBars(hidden: Bool) -> some View {
        if #available(iOS 16, *) {
            statusBarHidden(hidden).persistentSystemOverlays(hidden ? .hidden : .automatic)
        } else {
            statusBarHidden(hidden)   // no device that stays on iOS 15 has the bar at the bottom
        }
    }
}

private struct Shade: UIViewRepresentable {
    let isDim: Bool
    let touched: () -> Void

    func makeUIView(context: Context) -> ShadeView { ShadeView() }

    func updateUIView(_ view: ShadeView, context: Context) {
        view.touches.began = touched
        view.isDim = isDim
    }
}

/// Puts the shade and the recognizer in the window this view is in.
private final class ShadeView: UIView {
    let touches = Touches()
    private let shade = UIView()
    /// Half the value of a colour is about a quarter of its light, and still easy to read on black.
    private static let darkness: CGFloat = 0.5

    var isDim = false {
        didSet {
            guard isDim != oldValue else { return }
            UIView.animate(withDuration: isDim ? 2 : 0.15, delay: 0, options: .beginFromCurrentState) {
                self.shade.alpha = self.isDim ? Self.darkness : 0
            }
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        shade.removeFromSuperview()
        touches.view?.removeGestureRecognizer(touches)
        guard let window else { return }
        shade.backgroundColor = .black
        shade.alpha = isDim ? Self.darkness : 0
        shade.isUserInteractionEnabled = false
        shade.frame = window.bounds
        shade.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        shade.layer.zPosition = 1000   // a sheet is put into the window after it
        window.addSubview(shade)
        window.addGestureRecognizer(touches)
    }
}

/// Tells of every touch and takes none.
private final class Touches: UIGestureRecognizer {
    var began: () -> Void = {}

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        began()
        state = .failed
    }
}
