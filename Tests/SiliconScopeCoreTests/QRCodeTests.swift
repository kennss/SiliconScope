//
//  File:      QRCodeTests.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A pairing link drawn as a QR code must read back as the same link, in the size the Mac shows it.
//  Notes:     Read with Core Image's own detector, not the iPhone's camera.
//
import CoreImage
import XCTest
@testable import SiliconScopeCore
import SiliconScopeUI

final class QRCodeTests: XCTestCase {
    func testAPairingLinkReadsBackFromItsCode() throws {
        let link = PairingLink(name: "Yongsoo의 MacBook Air M1", host: "192.168.0.10", port: 7799,
                               token: String(repeating: "aB3_-", count: 9), tailnetAddress: "100.101.102.103:7799")
        let code = try XCTUnwrap(QRCode.image(link.url))
        XCTAssertEqual(code.width, code.height)

        let side = CGFloat(220)
        let shown = CIImage(cgImage: code).samplingNearest()
            .transformed(by: CGAffineTransform(scaleX: side / CGFloat(code.width), y: side / CGFloat(code.height)))
        let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        let found = detector?.features(in: shown).compactMap { ($0 as? CIQRCodeFeature)?.messageString } ?? []
        XCTAssertEqual(found, [link.url])
        XCTAssertEqual(found.first.flatMap { PairingLink($0) }, link)
    }

    func testTextThatDoesNotFitHasNoCode() {
        XCTAssertNil(QRCode.image(String(repeating: "x", count: 5000)))
    }
}
