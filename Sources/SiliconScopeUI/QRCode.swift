//
//  File:      QRCode.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Draws text as a QR code: a pairing link on the Mac, for the iPhone to scan.
//  Notes:     One pixel per module, scaled up without smoothing. Always black on white with a border of four modules,
//             whatever the theme: that is what scanners are made for. Core Image does the encoding.
//
import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

public enum QRCode {
    /// nil when the text is too long for a QR code (about 2.3 KB).
    public static func image(_ text: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let code = filter.outputImage else { return nil }
        let framed = code.composited(over: CIImage(color: .white).cropped(to: code.extent.insetBy(dx: -4, dy: -4)))
        return CIContext().createCGImage(framed, from: framed.extent)
    }
}

public struct QRCodeView: View {
    private let image: CGImage?

    public init(_ text: String) { image = QRCode.image(text) }

    public var body: some View {
        if let image {
            Image(decorative: image, scale: 1).interpolation(.none).resizable().scaledToFit()
        }
    }
}
