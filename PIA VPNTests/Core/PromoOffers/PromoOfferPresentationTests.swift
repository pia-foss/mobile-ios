//
//  PromoOfferPresentationTests.swift
//  PIA VPNTests
//
//  Copyright © 2026 Private Internet Access, Inc.
//

import UIKit
import XCTest

@testable import PIA_VPN

@MainActor
final class PromoOfferPresentationTests: XCTestCase {
    func testPresentsTheSheetOverFullScreenFromTheOwner() {
        let owner = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 375, height: 400))
        window.rootViewController = owner
        window.isHidden = false

        PromoOfferSheetHostingController.present(from: owner)

        XCTAssertTrue(
            owner.presentedViewController is PromoOfferSheetHostingController,
            "the sheet was not presented")
        XCTAssertEqual(owner.presentedViewController?.modalPresentationStyle, .overFullScreen)
    }
}
