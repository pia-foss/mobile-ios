//
//  AccountTests.swift
//  PIALibraryTests
//
//  Created by Davide De Rosa on 10/1/17.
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

@MainActor
class AccountTests: XCTestCase {
    private var observers = [NSObjectProtocol]()

    private let mock = MockProviders()

    private let live = Client.providers

    override func setUp() async throws {
        try await super.setUp()

        registerNotifications()

        Client.database = Client.Database(
            plain: UserDefaultsStore(group: "group.com.privateinternetaccess"),
            secure: StubSecureStore()
        ).truncate()
        Client.bootstrap()
        await Client.providers.accountProvider.cleanDatabase()
    }

    override func tearDown() {
        super.tearDown()

        unregisterNotifications()
    }

    func testMockLogin() async throws {
        try await __testLogin(factory: mock)
    }

    func testMockUpdate() async throws {
        try await __testLogin(factory: mock)
        try await __testUpdate(factory: mock)
    }

    func testMockLogout() async throws {
        try await __testLogin(factory: mock)
        await __testLogout(factory: mock)
    }

    func testMock() async throws {
        try await __testLogin(factory: mock)
        try await __testUpdate(factory: mock)
        await __testLogout(factory: mock)
    }

    private func __testLogin(factory: Client.Providers) async throws {
        let credentials = Credentials(username: "p0000000", password: "foobarbogus")

        _ = try await factory.accountProvider.login(with: LoginRequest(credentials: credentials))

        XCTAssert(factory.accountProvider.isLoggedIn)
        XCTAssertNotNil(factory.accountProvider.currentUser)
    }

    private func __testUpdate(factory: Client.Providers) async throws {
        let newEmail = "foobar+\(arc4random())@example.com"

        let accountInfo = try await factory.accountProvider.update(
            with: UpdateAccountRequest(email: newEmail), resetPassword: false, andPassword: "password")

        XCTAssertNotNil(accountInfo)
        XCTAssert(factory.accountProvider.isLoggedIn)
        XCTAssertNotNil(factory.accountProvider.currentUser)
        XCTAssertEqual(factory.accountProvider.currentUser?.info?.email, newEmail)
    }

    private func __testLogout(factory: Client.Providers) async {
        await factory.accountProvider.logout()

        XCTAssert(!factory.accountProvider.isLoggedIn)
        XCTAssertNil(factory.accountProvider.currentUser)
        XCTAssertNil(factory.accountProvider.currentUser?.info)
    }

    private func registerNotifications() {
        let nc = NotificationCenter.default
        observers.append(
            nc.addObserver(forName: .PIAAccountDidLogin, object: nil, queue: nil) { (notification) in
                print("Login succeeded")
                print("\tUser: \(notification.userInfo(for: .user) as UserAccount)")
            })
        observers.append(
            nc.addObserver(forName: .PIAAccountDidUpdate, object: nil, queue: nil) { (notification) in
                print("Account updated")
                print("\tInfo: \(notification.userInfo(for: .accountInfo) as AccountInfo)")
            })
        observers.append(
            nc.addObserver(forName: .PIAAccountDidRefresh, object: nil, queue: nil) { (notification) in
                print("Account refreshed")
            })
        observers.append(
            nc.addObserver(forName: .PIAAccountDidLogout, object: nil, queue: nil) { (notification) in
                print("Logged out")
            })
    }

    private func unregisterNotifications() {
        observers.forEach {
            NotificationCenter.default.removeObserver($0)
        }
    }
}
