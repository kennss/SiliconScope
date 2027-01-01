//
//  File:      ScanCodeView.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Reads a pairing link off a screen with the camera: the QR code the Mac app shows for a machine.
//  Notes:     AVFoundation, since VisionKit's scanner needs iOS 16 and an A12. The camera runs only while this is on
//             screen. Another QR code than a pairing link is said to be one, and scanning goes on.
//
@preconcurrency import AVFoundation   // AVCaptureSession may be started on any queue but isn't marked Sendable
import SwiftUI
import SiliconScopeFleet
import SiliconScopeUI

struct ScanCodeView: View {
    let onLink: (PairingLink) -> Void

    private enum Camera { case asking, ready, refused, missing }
    @State private var camera = Camera.asking
    @State private var sawOtherCode = false

    var body: some View {
        Group {
            switch camera {
            case .asking:
                Color.clear
            case .ready:
                CodeReader(onCode: read).ignoresSafeArea(edges: .bottom)
                    .overlay(alignment: .bottom) { hint }
            case .refused:
                message("SiliconScope isn't allowed to use the camera.", action: "Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
            case .missing:
                message("This device has no camera to scan with. Paste the pairing link instead.")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg.ignoresSafeArea())
        .task { await openCamera() }
    }

    private var hint: some View {
        Text(sawOtherCode
             ? "That code isn't a pairing link."
             : "Point the camera at the QR code SiliconScope shows on the Mac.")
            .font(.subheadline).foregroundColor(Theme.text)
            .multilineTextAlignment(.center)
            .padding(Space.card)
            .background(Theme.bg.opacity(0.8), in: RoundedRectangle(cornerRadius: Radius.card))
            .padding()
    }

    private func message(_ text: String, action: String? = nil, perform: @escaping () -> Void = {}) -> some View {
        VStack(spacing: Space.section) {
            Text(text).foregroundColor(Theme.text).multilineTextAlignment(.center)
            if let action { Button(action, action: perform) }
        }
        .padding()
    }

    private func openCamera() async {
        guard AVCaptureDevice.default(for: .video) != nil else { camera = .missing; return }
        camera = await AVCaptureDevice.requestAccess(for: .video) ? .ready : .refused
    }

    private func read(_ code: String) {
        guard let link = PairingLink(code) else { sawOtherCode = true; return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onLink(link)
    }
}

/// The camera's picture, reporting each QR code that comes into it.
private struct CodeReader: UIViewRepresentable {
    let onCode: (String) -> Void

    func makeUIView(context: Context) -> CodeReaderView { CodeReaderView(onCode: onCode) }
    func updateUIView(_ view: CodeReaderView, context: Context) { view.onCode = onCode }
    static func dismantleUIView(_ view: CodeReaderView, coordinator: ()) { view.stop() }
}

private final class CodeReaderView: UIView, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: (String) -> Void
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "ai.calidalab.SiliconScope.camera")   // starting the camera blocks
    private var lastCode: String?   // a code in view is reported many times a second

    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    private var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

    init(onCode: @escaping (String) -> Void) {
        self.onCode = onCode
        super.init(frame: .zero)
        preview.videoGravity = .resizeAspectFill
        preview.session = session
        guard let camera = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input) else { return }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]
        queue.async { [session] in session.startRunning() }
    }

    required init?(coder: NSCoder) { fatalError("not used from a nib") }

    func stop() {
        queue.async { [session] in session.stopRunning() }
    }

    /// The picture doesn't turn with the phone by itself.
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let connection = preview.connection, connection.isVideoOrientationSupported else { return }
        switch window?.windowScene?.interfaceOrientation {
        case .landscapeLeft:      connection.videoOrientation = .landscapeLeft
        case .landscapeRight:     connection.videoOrientation = .landscapeRight
        case .portraitUpsideDown: connection.videoOrientation = .portraitUpsideDown
        default:                  connection.videoOrientation = .portrait
        }
    }

    nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject],
                                    from connection: AVCaptureConnection) {
        guard let code = objects.lazy.compactMap({ ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }).first
        else { return }
        MainActor.assumeIsolated {   // on the main queue, as asked above
            guard code != lastCode else { return }
            lastCode = code
            onCode(code)
        }
    }
}
