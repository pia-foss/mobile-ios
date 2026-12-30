//
//  RequiredVPNActionTests.swift
//  PIALibraryTests
//
//  Copyright © 2026 Private Internet Access, Inc.
//
//  This file is part of the Private Internet Access iOS Client.
//
//  The Private Internet Access iOS Client is free software: you can redistribute it and/or
//  modify it under the terms of the GNU General Public License as published by the Free
//  Software Foundation, either version 3 of the License, or (at your option) any later version.
//
//  The Private Internet Access iOS Client is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
//  or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more
//  details.
//
//  You should have received a copy of the GNU General Public License along with the Private
//  Internet Access iOS Client.  If not, see <https://www.gnu.org/licenses/>.
//

import XCTest

@testable import PIALibrary

/// Covers which changes, made while preferences are being edited, need a VPN action once they are committed.
final class RequiredVPNActionTests: XCTestCase {
    override func setUp() {
        super.setUp()
        Client.database = Client.Database(group: "group.com.privateinternetaccess")
        let preferences = Client.preferences.editable()
        preferences.availableNetworks = ["Home"]
        preferences.nmtRulesEnabled = false
        preferences.commit()
    }

    override func tearDown() {
        let preferences = Client.preferences.editable()
        preferences.availableNetworks = []
        preferences.nmtRulesEnabled = false
        preferences.commit()
        super.tearDown()
    }

    func testNetworkScanWhileEditingNeedsNoVPNAction() {
        let pending = Client.preferences.editable()

        let scan = Client.preferences.editable()
        scan.availableNetworks = ["Home", "Cafe"]
        scan.commit()

        XCTAssertNil(pending.requiredVPNAction())
    }

    func testAutomationChangeWhileEditingStillReconnects() throws {
        let pending = Client.preferences.editable()

        let automation = Client.preferences.editable()
        automation.nmtRulesEnabled = true
        automation.commit()

        let action = try XCTUnwrap(pending.requiredVPNAction())
        XCTAssertFalse(action.canRetainConnection)
    }
}
