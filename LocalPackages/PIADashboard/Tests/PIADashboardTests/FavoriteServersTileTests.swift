//
//  FavoriteServersTileTests.swift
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

    struct FavoriteServersSelectionTests {

        private let germany = makeServer("Germany", country: "DE")
        private let france = makeServer("France", country: "FR")
        private let japan = makeServer("Japan", country: "JP")

        private func names(_ identifiers: [String], servers: [Server], showGeoServers: Bool = false) -> [String] {
            FavoriteServersTile.favorites(identifiers: identifiers, servers: servers, showGeoServers: showGeoServers).map(\.name)
        }

        @Test("The most recently added favorite comes first")
        func newestFirst() {
            #expect(names(["germany", "france", "japan"], servers: [germany, france, japan]) == ["Japan", "France", "Germany"])
        }

        @Test("A favorite stored twice shows once, and a favorite no longer in the server list is skipped")
        func duplicatesAndUnknown() {
            #expect(names(["germany", "gone", "germany", "france"], servers: [germany, france]) == ["France", "Germany"])
        }

        @Test("Geo-located favorites show only when geo servers are on", arguments: [false, true])
        func geo(showGeoServers: Bool) {
            let geo = makeServer("Bahamas", country: "BS", geo: true)

            let shown = names(["germany", "bahamas"], servers: [germany, geo], showGeoServers: showGeoServers)

            #expect(shown == (showGeoServers ? ["Bahamas", "Germany"] : ["Germany"]))
        }

        @Test("A dedicated IP matches its own favorite key, not the region's")
        func dedicatedIP() {
            let dedicated = makeServer("Germany", country: "DE", dipToken: "token")
            let key = FavoriteRegionUseCase.favoriteKey(identifier: "germany", isDipServer: true)

            let favorites = FavoriteServersTile.favorites(identifiers: [key], servers: [germany, dedicated], showGeoServers: false)

            #expect(favorites.count == 1)
            #expect(favorites.first?.isDedicated == true)
            #expect(favorites.first?.id == key)
        }

        @Test("The tile shows at most six favorites")
        func capped() {
            let servers = (1...8).map { makeServer("Server\($0)") }

            let shown = names(servers.map(\.identifier), servers: servers)

            #expect(shown == (3...8).reversed().map { "Server\($0)" })
        }
    }

    @MainActor
    final class FavoriteServersTileDependencySpy {
        var favorites: [FavoriteServersTile.Favorite] = []
        private(set) var emittedOutputs: [FavoriteServersTile.Output] = []

        /// Each `yield()` is one change to the favorites or servers. Buffered, so a test can yield before
        /// the stream effect starts listening.
        let favoritesUpdates: AsyncStream<Void>.Continuation
        private let favoritesUpdateStream: AsyncStream<Void>

        init() {
            (favoritesUpdateStream, favoritesUpdates) = AsyncStream.makeStream()
        }

        func makeDependencies() -> FavoriteServersTile.Dependencies {
            .init(
                currentFavorites: { [self] in favorites },
                favoritesUpdates: { [favoritesUpdateStream] in favoritesUpdateStream },
                emit: { [self] in emittedOutputs.append($0) }
            )
        }
    }

    @MainActor
    struct FavoriteServersTileStoreTests {

        private let spy = FavoriteServersTileDependencySpy()

        private func makeStore() -> TestStore<FavoriteServersTile.State, FavoriteServersTile.Action> {
            TestStore(
                initial: FavoriteServersTile.State(favorites: spy.favorites),
                reduce: FavoriteServersTile.Reducer(dependencies: spy.makeDependencies()).reduce
            )
        }

        @Test("Appearing reads the favorites, then follows their changes")
        func appearing() async throws {
            let germany = FavoriteServersTile.Favorite(makeServer("Germany", country: "DE"))
            spy.favorites = [germany]
            let sut = makeStore()

            sut.send(.onAppear)
            #expect(try #require(await sut.receive()) == .favoritesChanged([germany]))

            let offlineGermany = FavoriteServersTile.Favorite(makeServer("Germany", country: "DE", offline: true))
            spy.favorites = [offlineGermany]
            spy.favoritesUpdates.yield()
            #expect(try #require(await sut.receive()) == .favoritesChanged([offlineGermany]))
            spy.favoritesUpdates.finish()
            await sut.finish()

            #expect(sut.state.favorites.first?.isOffline == true)
        }

        @Test("Tapping a server asks the dashboard to select it")
        func tapOnline() async {
            let server = makeServer("Germany", country: "DE")
            let sut = makeStore()

            sut.send(.serverTapped(FavoriteServersTile.Favorite(server)))
            await sut.finish()

            #expect(spy.emittedOutputs == [.selectServer(server)])
        }

        @Test("Tapping an offline server does nothing")
        func tapOffline() async {
            let sut = makeStore()

            sut.send(.serverTapped(FavoriteServersTile.Favorite(makeServer("Germany", country: "DE", offline: true))))
            await sut.finish()

            #expect(spy.emittedOutputs.isEmpty)
        }
    }
#endif
