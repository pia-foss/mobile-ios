//
//  DefaultServerProviderBestServerTests.swift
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

import Foundation
import Testing

@testable import PIALibrary

/// Each case gives the provider its own database, so it never touches the shared `Client.database`
/// that other suites replace while running in parallel.
@Suite("DefaultServerProvider best server")
final class DefaultServerProviderBestServerTests {
    private let suiteName = "DefaultServerProviderBestServerTests.\(UUID().uuidString)"
    private let database: Client.Database
    private let serverProvider: DefaultServerProvider

    init() {
        database = Client.Database(plain: UserDefaultsStore(group: suiteName), secure: StubSecureStore())
        serverProvider = DefaultServerProvider(
            dedicatedIPServerMapper: ServerProviderFactory.makeDedicatedIPServerMapper(),
            database: database
        )
    }

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
    }

    @Test("Picks the fastest server eligible for automatic selection")
    func picksTheFastestEligibleServer() {
        serverProvider.currentServers = [
            makeServer("best-slow", ping: 80, isAutoRegion: true),
            makeServer("best-fast", ping: 20, isAutoRegion: true)
        ]

        #expect(serverProvider.bestServer?.identifier == "best-fast")
    }

    @Test("Skips a faster server that is not eligible for automatic selection")
    func skipsAFasterIneligibleServer() {
        serverProvider.currentServers = [
            makeServer("eligible", ping: 80, isAutoRegion: true),
            makeServer("ineligible", ping: 10, isAutoRegion: false)
        ]

        #expect(serverProvider.bestServer?.identifier == "eligible")
    }

    @Test("Skips a faster geo server")
    func skipsAFasterGeoServer() {
        serverProvider.currentServers = [
            makeServer("physical", ping: 80, isAutoRegion: true),
            makeServer("geo", ping: 10, isAutoRegion: true, geo: true)
        ]

        #expect(serverProvider.bestServer?.identifier == "physical")
    }

    @Test("Skips servers that have not been pinged")
    func skipsUnpingedServers() {
        serverProvider.currentServers = [
            makeServer("pinged", ping: 80, isAutoRegion: true),
            makeServer("unpinged", ping: nil, isAutoRegion: true)
        ]

        #expect(serverProvider.bestServer?.identifier == "pinged")
    }

    @Test("Has no best server when none is eligible for automatic selection")
    func noBestServerWithoutEligibleServers() {
        serverProvider.currentServers = [
            makeServer("ineligible-a", ping: 20, isAutoRegion: false),
            makeServer("ineligible-b", ping: 30, isAutoRegion: false)
        ]

        #expect(serverProvider.bestServer == nil)
    }

    private func makeServer(_ identifier: String, ping: Int?, isAutoRegion: Bool, geo: Bool = false) -> Server {
        if let ping {
            database.plain.setPing(ping, forServerIdentifier: identifier)
        }
        return Server(
            serial: "",
            name: identifier,
            country: "us",
            hostname: "\(identifier).invalid",
            pingAddress: nil,
            geo: geo,
            regionIdentifier: identifier,
            isAutoRegion: isAutoRegion
        )
    }
}
