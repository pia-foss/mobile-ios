//
//  DefaultVPNProviderInstallTests.swift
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

/// Locks when `DefaultVPNProvider.install(force:)` saves the profile, and that it always returns.
/// The callback version never called back when there was nothing to install, which hung any
/// caller waiting on it.
///
/// XCTest rather than Swift Testing: it swaps process-global `Client` providers, which the
/// parallel Swift Testing suites also read.
@MainActor
final class DefaultVPNProviderInstallTests: XCTestCase {

    /// `Client.configuration` only ever adds profiles, so one spy is registered for the whole run.
    private static let profile: SpyVPNProfile = {
        let profile = SpyVPNProfile()
        Client.configuration.addVPNProfile(profile)
        return profile
    }()

    private var originalAccountProvider: AccountProvider!
    private var originalVPNProvider: VPNProvider!
    private var provider: DefaultVPNProvider!
    private var account: StubAccountProvider!

    override func setUp() async throws {
        try await super.setUp()
        originalAccountProvider = Client.providers.accountProvider
        originalVPNProvider = Client.providers.vpnProvider

        Client.database = Client.Database(group: "group.com.privateinternetaccess")
        provider = DefaultVPNProvider()
        account = StubAccountProvider()
        account.isLoggedIn = true
        Client.providers.accountProvider = account
        Client.providers.vpnProvider = provider
        Self.profile.saveCount = 0
    }

    override func tearDown() async throws {
        Client.providers.accountProvider = originalAccountProvider
        Client.providers.vpnProvider = originalVPNProvider
        try await super.tearDown()
    }

    func testUnforcedInstallWhileDisconnectedReturnsWithoutSaving() async throws {
        try await provider.install(force: false)

        XCTAssertEqual(Self.profile.saveCount, 0)
    }

    /// No current user, so there is no configuration to save: reaching that check shows the
    /// forced install went on towards saving.
    func testForcedInstallFailsWithoutAConfigurationToSave() async {
        do {
            try await provider.install(force: true)
            XCTFail("expected the install to fail")
        } catch {
            XCTAssertEqual(error as? ClientError, .vpnProfileUnavailable)
        }
        XCTAssertEqual(Self.profile.saveCount, 0)
    }

    func testInstallWhileLoggedOutIsUnauthorized() async {
        account.isLoggedIn = false

        do {
            try await provider.install(force: true)
            XCTFail("expected the install to fail")
        } catch {
            XCTAssertEqual(error as? ClientError, .unauthorized)
        }
    }
}

/// Stands in for the PlatformSDK profile and counts the saves that reach it.
private final class SpyVPNProfile: VPNProfile {
    static let vpnType = KapePlatformSDKTunnelProfile.vpnType
    static let isTunnel = true

    private let saves = Mutex(0)

    var saveCount: Int {
        get {
            return saves.withLock { $0 }
        }
        set {
            saves.withLock { $0 = newValue }
        }
    }

    let serverAddress: String? = nil
    var native: Any? { nil }
    let connectionDate: Date? = nil

    func prepare() async throws {}

    func save(withConfiguration configuration: VPNConfiguration, force: Bool) async throws {
        saves.withLock { $0 += 1 }
    }

    func connect(withConfiguration configuration: VPNConfiguration) async throws {}
    func disconnect() async throws {}
    func updatePreferences() async throws {}
    func remove() async throws {}
    func requestLog() async throws -> String? {
        nil
    }
    func requestDataUsage() async throws -> Usage? {
        nil
    }
}
