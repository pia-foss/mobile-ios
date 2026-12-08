//
//  QuickConnectTileTests.swift
//  PIADashboard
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

#if os(iOS)
    import CoreArchitecture
    import PIAFavorites
    import PIALibrary
    import Testing

    @testable import PIADashboard

    struct QuickConnectSelectionTests {

        private let germany = makeServer("Germany", country: "DE")
        private let france = makeServer("France", country: "FR")
        private let japan = makeServer("Japan", country: "JP")

        /// Pings and addresses by server name.
        private func entries(
            historical: [Server] = [],
            current: [Server] = [],
            dipTokens: [String]? = nil,
            dedicatedIPs: [String: String] = [:],
            favoriteIdentifiers: [String] = [],
            showGeoServers: Bool = false,
            pings: [String: Int] = [:],
            addresses: [String: String] = [:]
        ) -> [QuickConnectTile.Entry] {
            QuickConnectTile.entries(
                historical: historical,
                current: current,
                dipTokens: dipTokens,
                dedicatedIPs: dedicatedIPs,
                favoriteIdentifiers: favoriteIdentifiers,
                showGeoServers: showGeoServers,
                pingTime: { pings[$0.name] },
                ipAddress: { addresses[$0.name] }
            )
        }

        @Test("Recent servers come first, newest first, then the fastest others")
        func recentThenFastest() {
            let italy = makeServer("Italy", country: "IT")

            let shown = entries(
                historical: [germany, france],
                current: [germany, france, japan, italy],
                pings: ["Japan": 80, "Italy": 20]
            )

            #expect(shown.map(\.name) == ["France", "Germany", "Italy", "Japan"])
        }

        @Test("Servers that never answered a ping fill in last")
        func unpingedLast() {
            let shown = entries(current: [germany, france, japan], pings: ["Japan": 900])

            #expect(shown.first?.name == "Japan")
        }

        @Test("The fill takes one server per country")
        func onePerCountry() {
            let berlin = makeServer("Berlin", country: "DE")

            let shown = entries(current: [germany, berlin, france], pings: ["Germany": 50, "Berlin": 10, "France": 30])

            #expect(shown.map(\.name) == ["Berlin", "France"])
        }

        @Test("The tile shows at most six servers")
        func capped() {
            let servers = (1...8).map { makeServer("Server\($0)", country: "C\($0)") }

            let shown = entries(historical: Array(servers.prefix(2)), current: servers)

            #expect(shown.count == QuickConnectTile.maxServers)
            #expect(shown.prefix(2).map(\.name) == ["Server2", "Server1"])
        }

        @Test("A recent dedicated IP shows while the account has its token")
        func dedicatedIPKept() {
            let dedicated = makeServer("Germany", country: "DE", dipToken: "token")

            #expect(entries(historical: [dedicated], dipTokens: ["token"]).map(\.isDedicated) == [true])
        }

        @Test(
            "A recent dedicated IP is dropped once the account lost its token",
            arguments: [nil, ["other"]] as [[String]?]
        )
        func dedicatedIPWithoutToken(dipTokens: [String]?) {
            let dedicated = makeServer("Germany", country: "DE", dipToken: "token")

            #expect(entries(historical: [dedicated], dipTokens: dipTokens).isEmpty)
        }

        @Test("A recent dedicated IP is dropped when its address changed", arguments: ["1.1.1.1", "2.2.2.2"])
        func dedicatedIPAddress(address: String) {
            let dedicated = makeServer("Germany", country: "DE", dipToken: "token")

            let shown = entries(
                historical: [dedicated],
                dipTokens: ["token"],
                dedicatedIPs: ["token": "1.1.1.1"],
                addresses: ["Germany": address]
            )

            #expect(shown.count == (address == "1.1.1.1" ? 1 : 0))
        }

        @Test("Geo-located servers show only when geo servers are on", arguments: [false, true])
        func geo(showGeoServers: Bool) {
            let bahamas = makeServer("Bahamas", country: "BS", geo: true)
            let panama = makeServer("Panama", country: "PA", geo: true)

            let shown = entries(historical: [bahamas, germany], current: [panama], showGeoServers: showGeoServers)

            #expect(shown.map(\.name) == (showGeoServers ? ["Germany", "Bahamas", "Panama"] : ["Germany"]))
        }

        @Test("Hiding geo servers still drops dedicated IPs the account lost")
        func geoOffKeepsDedicatedIPChecks() {
            let dedicated = makeServer("Germany", country: "DE", dipToken: "token")

            #expect(entries(historical: [dedicated, france], showGeoServers: false).map(\.name) == ["France"])
        }

        @Test("Favorites show the heart, dedicated IPs by their own key")
        func favorites() {
            let dedicated = makeServer("Japan", country: "JP", dipToken: "token")
            let dedicatedKey = FavoriteRegionUseCase.favoriteKey(identifier: "japan", isDipServer: true)

            let shown = entries(
                historical: [dedicated, germany, france],
                dipTokens: ["token"],
                favoriteIdentifiers: ["germany", dedicatedKey]
            )

            #expect(shown.map(\.isFavorite) == [false, true, true])
        }
    }

    @MainActor
    final class QuickConnectTileDependencySpy {
        var entries: [QuickConnectTile.Entry] = []
        private(set) var emittedOutputs: [QuickConnectTile.Output] = []

        /// Each `yield()` is one change to the servers, pings or favorites. Buffered, so a test can yield
        /// before the stream effect starts listening.
        let entriesUpdates: AsyncStream<Void>.Continuation
        private let entriesUpdateStream: AsyncStream<Void>

        init() {
            (entriesUpdateStream, entriesUpdates) = AsyncStream.makeStream()
        }

        func makeDependencies() -> QuickConnectTile.Dependencies {
            .init(
                currentEntries: { [self] in entries },
                entriesUpdates: { [entriesUpdateStream] in entriesUpdateStream },
                emit: { [self] in emittedOutputs.append($0) }
            )
        }
    }

    @MainActor
    struct QuickConnectTileStoreTests {

        private let spy = QuickConnectTileDependencySpy()

        private func makeStore() -> TestStore<QuickConnectTile.State, QuickConnectTile.Action> {
            TestStore(
                initial: QuickConnectTile.State(entries: spy.entries),
                reduce: QuickConnectTile.Reducer(dependencies: spy.makeDependencies()).reduce
            )
        }

        @Test("Appearing reads the servers, then follows their changes")
        func appearing() async throws {
            let germany = QuickConnectTile.Entry(makeServer("Germany", country: "DE"), isFavorite: false)
            spy.entries = [germany]
            let sut = makeStore()

            sut.send(.onAppear)
            #expect(try #require(await sut.receive()) == .entriesChanged([germany]))

            let favoriteGermany = QuickConnectTile.Entry(makeServer("Germany", country: "DE"), isFavorite: true)
            spy.entries = [favoriteGermany]
            spy.entriesUpdates.yield()
            #expect(try #require(await sut.receive()) == .entriesChanged([favoriteGermany]))
            spy.entriesUpdates.finish()
            await sut.finish()

            #expect(sut.state.entries.first?.isFavorite == true)
        }

        @Test("Tapping a server asks the dashboard to select it")
        func tapOnline() async {
            let server = makeServer("Germany", country: "DE")
            let sut = makeStore()

            sut.send(.serverTapped(QuickConnectTile.Entry(server, isFavorite: false)))
            await sut.finish()

            #expect(spy.emittedOutputs == [.selectServer(server)])
        }

        @Test("Tapping an offline server does nothing")
        func tapOffline() async {
            let sut = makeStore()

            sut.send(.serverTapped(QuickConnectTile.Entry(makeServer("Germany", country: "DE", offline: true), isFavorite: false)))
            await sut.finish()

            #expect(spy.emittedOutputs.isEmpty)
        }
    }
#endif
