//
//  ServiceQualityConsentTests.swift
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

class ServiceQualityConsentTests: XCTestCase {
    private let mock = MockProviders()

    override func setUp() {
        super.setUp()

        Client.database = Client.Database(group: "group.com.privateinternetaccess").truncate()
    }

    override func tearDown() {
        Client.database.truncate()
        super.tearDown()
    }

    @MainActor
    func testCleanDatabasePreservesServiceQualityConsentDecision() async {
        let preferences = Client.preferences.editable()
        preferences.hasRespondedToServiceQualityConsent = true
        preferences.shareServiceQualityData = true
        preferences.versionWhenServiceQualityOpted = "1.2.3"
        preferences.debugLogging = true
        preferences.commit()

        await mock.accountProvider.cleanDatabase()

        XCTAssertTrue(
            Client.preferences.hasRespondedToServiceQualityConsent,
            "Logging out must not re-trigger the consent screen for a user who already answered it"
        )
        XCTAssertTrue(
            Client.preferences.shareServiceQualityData,
            "The consent decision itself must survive too, or an accepted user is silently flipped to opted-out"
        )
        XCTAssertEqual(Client.preferences.versionWhenServiceQualityOpted, "1.2.3")
        XCTAssertFalse(
            Client.preferences.debugLogging,
            "Sanity check: cleanDatabase() should still reset unrelated preferences"
        )
    }

    @MainActor
    func testPreConsentResetCommitDoesNotWipeVersionWhenServiceQualityOptedBeforeLogout() async {
        let preferences = Client.preferences.editable()
        preferences.hasRespondedToServiceQualityConsent = true
        preferences.shareServiceQualityData = true
        preferences.versionWhenServiceQualityOpted = "1.2.3"
        preferences.commit()

        // Mirrors `AppPreferences.reset()` running before `cleanDatabase()`: a preferences reset ahead of
        // a logout must not reach the entries-preserved-across-reset list below. (The app's logouts reset
        // afterwards today, e.g. `SideMenuCoordinator`, but nothing in the library guarantees that order.)
        Client.preferences.editable().reset().commit()

        await mock.accountProvider.cleanDatabase()

        XCTAssertEqual(
            Client.preferences.versionWhenServiceQualityOpted,
            "1.2.3",
            "The pre-logout preferences reset must not silently wipe the opted-in version before cleanDatabase() runs"
        )
    }

    func testHasExplicitShareServiceQualityDataValueDetectsAnExplicitReject() {
        // An explicit reject (shareServiceQualityData = false) must still count as "answered" —
        // it must not collapse to the same signal as never having been asked.
        let preferences = Client.preferences.editable()
        preferences.shareServiceQualityData = false
        preferences.commit()

        XCTAssertTrue(Client.preferences.hasExplicitShareServiceQualityDataValue)
    }

    func testHasExplicitShareServiceQualityDataValueIsFalseBeforeAnyAnswer() {
        // setUp() truncates the suite, so this runs against a genuinely unwritten key.
        XCTAssertFalse(Client.preferences.hasExplicitShareServiceQualityDataValue)
    }

    func testBoolPreferenceGettersDistinguishUnwrittenFromFalse() {
        XCTAssertNil(Client.database.plain.debugLogging)
        XCTAssertNil(Client.database.plain.hasRespondedToServiceQualityConsent)
        XCTAssertNil(Client.database.plain.shareServiceQualityData)
    }
}
