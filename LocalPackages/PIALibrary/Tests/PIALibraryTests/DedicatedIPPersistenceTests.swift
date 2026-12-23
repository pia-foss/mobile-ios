//
//  DedicatedIPPersistenceTests.swift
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

/// Covers what it takes for a Dedicated IP region to survive a relaunch.
final class DedicatedIPPersistenceTests: XCTestCase {

    private var originalServerProvider: ServerProvider!
    private var originalAccountProvider: AccountProvider!

    override func setUpWithError() throws {
        try super.setUpWithError()
        originalServerProvider = Client.providers.serverProvider
        originalAccountProvider = Client.providers.accountProvider
        Client.database = Client.Database(group: "group.com.privateinternetaccess").truncate()
    }

    override func tearDown() {
        Client.database.truncate()
        Client.providers.serverProvider = originalServerProvider
        Client.providers.accountProvider = originalAccountProvider
        super.tearDown()
    }

    // MARK: - Cache round trip

    func testDedicatedIPCredentialsSurviveTheCacheRoundTrip() throws {
        let server = makeDedicatedIPServer()

        let decoded = try JSONDecoder().decode(Server.self, from: JSONEncoder().encode(server))

        // `dipUsername` keys the keychain password and cannot be recomputed once dropped.
        XCTAssertEqual(decoded.dipToken, server.dipToken)
        XCTAssertEqual(decoded.dipUsername, server.dipUsername)
        XCTAssertEqual(decoded.dipStatus, server.dipStatus)
        XCTAssertEqual(decoded.dipExpire, server.dipExpire)
    }

    func testDedicatedIPCredentialsSurviveTheCachedServersStore() throws {
        let server = makeDedicatedIPServer()

        Client.database.plain.cachedServers = [server]
        // Drop the in-memory copy so the read comes back through the persisted JSON.
        Client.database = Client.Database(group: "group.com.privateinternetaccess")

        let cached = try XCTUnwrap(Client.database.plain.cachedServers.first)
        XCTAssertEqual(cached.dipUsername, server.dipUsername)
        XCTAssertEqual(cached.dipStatus, server.dipStatus)
        XCTAssertEqual(cached.dipExpire, server.dipExpire)
    }

    // MARK: - Selection

    func testPreferredServerSurvivesACommitTakenWhileTheServerIsMissing() {
        let dipServer = makeDedicatedIPServer()
        Client.database.plain.cachedServers = [dipServer]
        Client.database.plain.preferredServer = dipServer

        // A refresh without the DIP region: the getter can no longer resolve it.
        Client.database.plain.cachedServers = [makeRegularServer()]
        XCTAssertNil(Client.database.plain.preferredServer)

        // Bootstrap snapshots and commits the preferences on every launch.
        Client.preferences.editable().commit()

        Client.database.plain.cachedServers = [dipServer]
        XCTAssertEqual(Client.database.plain.preferredServer?.identifier, dipServer.identifier)
        XCTAssertEqual(Client.database.plain.preferredServer?.dipToken, dipServer.dipToken)
    }

    func testLastConnectedRegionSurvivesACommitTakenWhileTheServerIsMissing() {
        let dipServer = makeDedicatedIPServer()
        Client.database.plain.cachedServers = [dipServer]
        Client.database.plain.lastConnectedRegion = dipServer

        Client.database.plain.cachedServers = [makeRegularServer()]
        Client.preferences.editable().commit()

        Client.database.plain.cachedServers = [dipServer]
        XCTAssertEqual(Client.database.plain.lastConnectedRegion?.identifier, dipServer.identifier)
    }

    func testPreferredServerIsStillClearedWhenTheSelectionResolves() {
        let server = makeRegularServer()
        Client.database.plain.cachedServers = [server]
        Client.database.plain.preferredServer = server
        XCTAssertNotNil(Client.database.plain.preferredServer)

        // Choosing automatic while the server list is healthy must still clear the selection.
        Client.database.plain.preferredServer = nil

        XCTAssertNil(Client.database.plain.preferredServer)
        Client.database.plain.cachedServers = [server]
        XCTAssertNil(Client.database.plain.preferredServer)
    }

    // MARK: - Removal

    func testRemovingTheSelectedDedicatedIPClearsTheSelection() {
        let dipServer = makeDedicatedIPServer()
        let provider = makeLoggedInProvider()
        provider.currentServers = [dipServer, makeRegularServer()]
        Client.database.plain.preferredServer = dipServer

        provider.removeDIPToken(dipServer.dipToken!)

        // Re-adding the same token must not resurrect the stale selection.
        provider.currentServers = [dipServer, makeRegularServer()]
        XCTAssertNil(Client.database.plain.preferredServer)
    }

    func testRemovingAnUnselectedDedicatedIPKeepsTheSelection() {
        let dipServer = makeDedicatedIPServer()
        let regularServer = makeRegularServer()
        let provider = makeLoggedInProvider()
        provider.currentServers = [dipServer, regularServer]
        Client.database.plain.preferredServer = regularServer

        provider.removeDIPToken(dipServer.dipToken!)

        XCTAssertEqual(Client.database.plain.preferredServer?.identifier, regularServer.identifier)
    }

    // MARK: - Refresh

    func testDownloadKeepsCachedDedicatedIPServersWhenNoTokensAreReadable() throws {
        let dipServer = makeDedicatedIPServer()
        let webServices = MockWebServices()
        webServices.serversBundle = { ServersBundle(servers: [self.makeRegularServer()], configuration: nil) }

        let provider = DefaultServerProvider(
            webServices: webServices,
            dedicatedIPServerMapper: MockDedicatedIPServerMapper()
        )
        Client.providers.serverProvider = provider
        provider.currentServers = [dipServer]

        // No readable DIP tokens, as when the keychain is locked.
        XCTAssertTrue(Client.database.secure.dipTokens()?.isEmpty ?? true)

        let downloaded = expectation(description: "download")
        provider.download { _, _ in downloaded.fulfill() }
        wait(for: [downloaded], timeout: 5.0)

        XCTAssertTrue(provider.currentServers.contains { $0.dipToken == dipServer.dipToken })
        XCTAssertTrue(provider.currentServers.contains { $0.identifier == "regular-server" })
    }

    func testDownloadMergesTheDedicatedIPServersIntoTheBundle() {
        useDIPTokens(["dip-token-123"])
        let dipServer = makeDedicatedIPServer()
        let webServices = MockWebServices()
        webServices.serversBundle = { ServersBundle(servers: [self.makeRegularServer()], configuration: nil) }
        var requestedTokens: [String]?
        webServices.dedicatedIPsHandler = { tokens throws(ClientError) in
            requestedTokens = tokens
            return [self.makeDedicatedIPInformation()]
        }
        let mapper = MockDedicatedIPServerMapper()
        mapper.result = .success([dipServer])
        let provider = makeLoggedInProvider(webServices: webServices, mapper: mapper)

        let downloaded = expectation(description: "download")
        var receivedError: Error?
        provider.download { _, error in
            receivedError = error
            downloaded.fulfill()
        }
        wait(for: [downloaded], timeout: 5.0)

        XCTAssertNil(receivedError)
        XCTAssertEqual(requestedTokens, ["dip-token-123"])
        XCTAssertTrue(provider.currentServers.contains { $0.dipToken == dipServer.dipToken })
        XCTAssertTrue(provider.currentServers.contains { $0.identifier == "regular-server" })
    }

    func testDownloadLogsOutWhenFetchingTheDedicatedIPsIsUnauthorized() {
        useDIPTokens(["dip-token-123"])
        let webServices = MockWebServices()
        webServices.serversBundle = { ServersBundle(servers: [self.makeRegularServer()], configuration: nil) }
        webServices.dedicatedIPsHandler = { _ throws(ClientError) in throw .unauthorized }
        let account = StubAccountProvider()
        let provider = makeLoggedInProvider(webServices: webServices, account: account)

        let unauthorized = expectation(forNotification: .PIAUnauthorized, object: nil)
        let downloaded = expectation(description: "download")
        var receivedError: Error?
        provider.download { _, error in
            receivedError = error
            downloaded.fulfill()
        }
        wait(for: [unauthorized, downloaded], timeout: 5.0)

        XCTAssertEqual(account.logoutCount, 1)
        XCTAssertEqual(receivedError as? ClientError, .unauthorized)
    }

    func testDownloadStaysLoggedInWhenFetchingTheDedicatedIPsFailsOtherwise() {
        useDIPTokens(["dip-token-123"])
        let webServices = MockWebServices()
        webServices.serversBundle = { ServersBundle(servers: [self.makeRegularServer()], configuration: nil) }
        webServices.dedicatedIPsHandler = { _ throws(ClientError) in throw .malformedResponseData }
        let account = StubAccountProvider()
        let provider = makeLoggedInProvider(webServices: webServices, account: account)

        let downloaded = expectation(description: "download")
        var receivedError: Error?
        provider.download { _, error in
            receivedError = error
            downloaded.fulfill()
        }
        wait(for: [downloaded], timeout: 5.0)

        XCTAssertEqual(account.logoutCount, 0)
        XCTAssertEqual(receivedError as? ClientError, .malformedResponseData)
    }

    func testDownloadAppliesTheBundleWhenFetchingTheDedicatedIPsFails() {
        useDIPTokens(["dip-token-123"])
        let dipServer = makeDedicatedIPServer()
        let webServices = MockWebServices()
        webServices.serversBundle = { ServersBundle(servers: [self.makeRegularServer()], configuration: nil) }
        webServices.dedicatedIPsHandler = { _ throws(ClientError) in throw .backendUnavailable }
        let provider = makeLoggedInProvider(webServices: webServices)
        provider.currentServers = [dipServer]

        let downloaded = expectation(description: "download")
        var receivedError: Error?
        provider.download { _, error in
            receivedError = error
            downloaded.fulfill()
        }
        wait(for: [downloaded], timeout: 5.0)

        XCTAssertEqual(receivedError as? ClientError, .backendUnavailable)
        XCTAssertTrue(provider.currentServers.contains { $0.dipToken == dipServer.dipToken })
        XCTAssertTrue(provider.currentServers.contains { $0.identifier == "regular-server" })
    }

    func testDownloadAppliesTheBundleWhenMappingTheDedicatedIPsFails() {
        useDIPTokens(["dip-token-123"])
        let dipServer = makeDedicatedIPServer()
        let webServices = MockWebServices()
        webServices.serversBundle = { ServersBundle(servers: [self.makeRegularServer()], configuration: nil) }
        webServices.dedicatedIPsHandler = { _ throws(ClientError) in [self.makeDedicatedIPInformation()] }
        let mapper = MockDedicatedIPServerMapper()
        mapper.result = .failure(.malformedResponseData)
        let provider = makeLoggedInProvider(webServices: webServices, mapper: mapper)
        provider.currentServers = [dipServer]

        let downloaded = expectation(description: "download")
        var receivedError: Error?
        provider.download { _, error in
            receivedError = error
            downloaded.fulfill()
        }
        wait(for: [downloaded], timeout: 5.0)

        XCTAssertEqual(receivedError as? ClientError, .malformedResponseData)
        XCTAssertTrue(provider.currentServers.contains { $0.dipToken == dipServer.dipToken })
        XCTAssertTrue(provider.currentServers.contains { $0.identifier == "regular-server" })
    }

    // MARK: - Activation

    func testActivatingADedicatedIPTokenAddsTheActiveServer() throws {
        let dipServer = makeDedicatedIPServer()
        let webServices = MockWebServices()
        var requestedTokens: [String]?
        webServices.dedicatedIPsHandler = { tokens throws(ClientError) in
            requestedTokens = tokens
            return [self.makeDedicatedIPInformation()]
        }
        let mapper = MockDedicatedIPServerMapper()
        mapper.result = .success([dipServer])
        let provider = makeLoggedInProvider(webServices: webServices, mapper: mapper)
        provider.currentServers = [makeRegularServer()]

        let activated = expectation(description: "activate")
        var result: Result<Server, ClientError>?
        provider.activateDIPToken("dip-token-123") {
            result = $0
            activated.fulfill()
        }
        wait(for: [activated], timeout: 5.0)

        XCTAssertEqual(requestedTokens, ["dip-token-123"])
        XCTAssertEqual(mapper.mappedDedicatedIPs.map(\.dipToken), ["dip-token-123"])
        XCTAssertEqual(try result?.get().dipToken, dipServer.dipToken)
        XCTAssertTrue(provider.currentServers.contains { $0.dipToken == dipServer.dipToken })
    }

    func testActivatingADedicatedIPTokenPassesUnauthorizedThrough() {
        let webServices = MockWebServices()
        webServices.dedicatedIPsHandler = { _ throws(ClientError) in throw .unauthorized }
        let provider = makeLoggedInProvider(webServices: webServices)

        let activated = expectation(description: "activate")
        var result: Result<Server, ClientError>?
        provider.activateDIPToken("dip-token-123") {
            result = $0
            activated.fulfill()
        }
        wait(for: [activated], timeout: 5.0)

        guard case .failure(let error) = result else {
            return XCTFail("Expected a failure, got \(String(describing: result))")
        }
        XCTAssertEqual(error, .unauthorized)
    }

    // MARK: - Renewal

    func testHandlingDIPTokenExpirationRenewsTheToken() {
        let webServices = MockWebServices()
        let provider = makeLoggedInProvider(webServices: webServices)

        let renewed = expectation(description: "renew")
        var receivedError: Error?
        var calledBackOnMainThread = false
        provider.handleDIPTokenExpiration(dipToken: "dip-token-123") { error in
            receivedError = error
            calledBackOnMainThread = Thread.isMainThread
            renewed.fulfill()
        }
        wait(for: [renewed], timeout: 5.0)

        XCTAssertNil(receivedError)
        XCTAssertTrue(calledBackOnMainThread)
        XCTAssertEqual(webServices.renewedDedicatedIPTokens, ["dip-token-123"])
    }

    func testHandlingDIPTokenExpirationPassesTheRenewalErrorThrough() {
        let webServices = MockWebServices()
        webServices.renewDedicatedIPError = .backendUnavailable
        let provider = makeLoggedInProvider(webServices: webServices)

        let renewed = expectation(description: "renew")
        var receivedError: Error?
        var calledBackOnMainThread = false
        provider.handleDIPTokenExpiration(dipToken: "dip-token-123") { error in
            receivedError = error
            calledBackOnMainThread = Thread.isMainThread
            renewed.fulfill()
        }
        wait(for: [renewed], timeout: 5.0)

        XCTAssertEqual(receivedError as? ClientError, .backendUnavailable)
        XCTAssertTrue(calledBackOnMainThread)
        XCTAssertEqual(webServices.renewedDedicatedIPTokens, ["dip-token-123"])
    }

    // MARK: - Helpers

    private func makeLoggedInProvider(
        webServices: MockWebServices? = nil,
        mapper: MockDedicatedIPServerMapper = MockDedicatedIPServerMapper(),
        account: StubAccountProvider = StubAccountProvider()
    ) -> DefaultServerProvider {
        account.isLoggedIn = true
        Client.providers.accountProvider = account

        let provider = DefaultServerProvider(webServices: webServices, dedicatedIPServerMapper: mapper)
        Client.providers.serverProvider = provider
        return provider
    }

    /// Keeps the Dedicated IP tokens in memory, since the keychain isn't available to these tests.
    private func useDIPTokens(_ tokens: [String]) {
        Client.database = Client.Database(
            plain: UserDefaultsStore(group: "group.com.privateinternetaccess"),
            secure: StubSecureStore(dipTokens: tokens)
        )
    }

    private func makeDedicatedIPInformation() -> DedicatedIPInformation {
        DedicatedIPInformation(
            id: "dip-server",
            ip: "1.2.3.4",
            cn: "dip-cn",
            groups: ["wg"],
            dipExpire: 2_000_000_000,
            dipToken: "dip-token-123",
            status: .active
        )
    }

    private func makeDedicatedIPServer() -> Server {
        return Server(
            serial: "serial",
            name: "My Dedicated IP",
            country: "de",
            hostname: "dip-server.invalid",
            pingAddress: nil,
            dipExpire: Date(timeIntervalSince1970: 2_000_000_000),
            dipToken: "dip-token-123",
            dipStatus: .active,
            dipUsername: "dedicated_ip_dip-token-123_ab12cd34",
            regionIdentifier: "dip-server"
        )
    }

    private func makeRegularServer() -> Server {
        return Server(
            serial: "",
            name: "Regular",
            country: "de",
            hostname: "regular-server.invalid",
            pingAddress: nil,
            regionIdentifier: "regular"
        )
    }
}
