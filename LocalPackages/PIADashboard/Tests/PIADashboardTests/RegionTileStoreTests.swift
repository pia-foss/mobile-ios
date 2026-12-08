//
//  RegionTileStoreTests.swift
//  PIADashboardTests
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
    import CoreGraphics
    import PIALocalizations
    import Testing

    @testable import PIADashboard

    @MainActor
    final class RegionTileDependencySpy {
        var connection = RegionTile.Connection()
        private(set) var regionListOpenings = 0

        /// Each `yield()` is one connection update. Buffered, so a test can yield before the stream effect
        /// starts listening.
        let connectionUpdates: AsyncStream<Void>.Continuation
        private let connectionUpdateStream: AsyncStream<Void>

        init() {
            (connectionUpdateStream, connectionUpdates) = AsyncStream.makeStream()
        }

        func makeDependencies() -> RegionTile.Dependencies {
            .init(
                currentConnection: { [self] in connection },
                connectionUpdates: { [connectionUpdateStream] in connectionUpdateStream },
                openRegionList: { [self] in regionListOpenings += 1 }
            )
        }
    }

    extension RegionTile.Server {
        static let berlin = RegionTile.Server(name: "DE Berlin", location: .init(latitude: 52.52, longitude: 13.4))
    }

    @MainActor
    struct RegionTileStoreTests {

        private let spy = RegionTileDependencySpy()

        private func makeStore() -> TestStore<RegionTile.State, RegionTile.Action> {
            TestStore(initial: RegionTile.State(), reduce: RegionTile.Reducer(dependencies: spy.makeDependencies()).reduce)
        }

        @Test("Appearing reads the connection, then rereads it on every update")
        func appearing() async throws {
            let sut = makeStore()
            let connecting = RegionTile.Connection(server: .berlin, status: .connecting)
            let connected = RegionTile.Connection(server: .berlin, status: .connected)
            spy.connection = connecting

            sut.send(.onAppear)
            #expect(try #require(await sut.receive()) == .connectionChanged(connecting))

            spy.connection = connected
            spy.connectionUpdates.yield()
            #expect(try #require(await sut.receive()) == .connectionChanged(connected))
            spy.connectionUpdates.finish()
            await sut.finish()

            #expect(sut.state.connection == connected)
        }

        @Test("Tapping opens the region list")
        func tapping() async {
            let sut = makeStore()

            sut.send(.tapped)
            await sut.finish()

            #expect(spy.regionListOpenings == 1)
        }

        @Test(
            "The title names the server, Automatic's pick while connected, or the transition in progress",
            arguments: [
                (RegionTile.Connection(server: .berlin), "DE Berlin"),
                (.init(server: .berlin, status: .connected), "DE Berlin"),
                (.init(), L10n.Global.automatic),
                (.init(automaticServerName: "Spain"), L10n.Global.automatic),
                (.init(automaticServerName: "Spain", status: .connected), "\(L10n.Global.automatic) (Spain)"),
                (.init(status: .connected), L10n.Global.automatic),
                (.init(server: .berlin, status: .connecting), L10n.Dashboard.Vpn.connecting),
                (.init(status: .disconnecting), L10n.Dashboard.Vpn.disconnecting)
            ]
        )
        func title(connection: RegionTile.Connection, expected: String) {
            #expect(connection.title == expected)
        }

        @Test(
            "A location lands where the map graphic shows it",
            arguments: [
                // The map's top-left corner.
                (RegionTile.Location(latitude: 83.65, longitude: -168.12), CGPoint(x: 0, y: 0)),
                // Longitudes west of the map's left edge wrap around to its right.
                (.init(latitude: 0, longitude: -170), CGPoint(x: 359.65, y: 116.01)),
                (.init(latitude: 52.52, longitude: 13.4), CGPoint(x: 182.29, y: 56.9))
            ]
        )
        func mapPoint(location: RegionTile.Location, expected: CGPoint) throws {
            let point = try #require(location.point(onMapOf: CGSize(width: 360, height: 180)))

            #expect(abs(point.x - expected.x) < 0.01)
            #expect(abs(point.y - expected.y) < 0.01)
        }

        @Test("A location off the map graphic has no dot", arguments: [-60.0, 85.0])
        func offMap(latitude: Double) {
            #expect(RegionTile.Location(latitude: latitude, longitude: 0).point(onMapOf: CGSize(width: 360, height: 180)) == nil)
        }
    }
#endif
