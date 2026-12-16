//
//  ProductTests.swift
//  PIALibraryTests-iOS
//
//  Created by Jose Antonio Blaya Garcia on 19/07/2019.
//  Copyright © 2020 Private Internet Access, Inc.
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

final class ProductTests: XCTestCase {

    private let mock = MockProviders()
    private let subscriptionProductIds = [
        "com.privateinternetaccess.subscription.1month",
        "com.privateinternetaccess.subscription.1year"
    ]

    override func setUp() {
        super.setUp()
        // Other test classes replace the shared account provider, so put the mock back.
        Client.useMockAccountProvider()
    }

    override func tearDown() {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testMockProductIdentifiers() async {
        do {
            let subscriptionInfo = try await mock.accountProvider.subscriptionInformation()
            XCTAssertNotNil(subscriptionInfo)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

    }

    @MainActor
    func testMockTrialsUserNotEligible() async {
        do {
            let subscriptionInfo = try await mock.accountProvider.subscriptionInformation()
            XCTAssertNotNil(subscriptionInfo)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

    }

    @MainActor
    func testMockTrialsUserEligible() async {
        Client.useMockInAppProviderWithoutReceipt()
        do {
            let subscriptionInfo = try await mock.accountProvider.subscriptionInformation()
            XCTAssertNotNil(subscriptionInfo)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

    }

    @MainActor
    func testMockTrialsUserEligibleButTrialsDisabledOnBackend() async {
        Client.useMockInAppProviderWithReceipt()
        do {
            let subscriptionInfo = try await mock.accountProvider.subscriptionInformation()
            XCTAssertNotNil(subscriptionInfo)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

    }

}
