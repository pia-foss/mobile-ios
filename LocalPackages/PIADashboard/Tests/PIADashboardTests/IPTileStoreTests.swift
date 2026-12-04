//
//  IPTileStoreTests.swift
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
    import Testing

    @testable import PIADashboard

    @MainActor
    final class IPTileDependencySpy {
        var currentAddresses = IPTile.Addresses()

        /// Buffered, so a test can yield before the stream effect starts listening.
        let addressUpdates: AsyncStream<IPTile.Addresses>.Continuation
        private let addressUpdateStream: AsyncStream<IPTile.Addresses>

        init() {
            (addressUpdateStream, addressUpdates) = AsyncStream.makeStream()
        }

        func makeDependencies() -> IPTile.Dependencies {
            .init(
                currentAddresses: { [self] in currentAddresses },
                addressUpdates: { [addressUpdateStream] in addressUpdateStream }
            )
        }
    }

    @MainActor
    struct IPTileStoreTests {

        private let spy = IPTileDependencySpy()

        private func makeStore(state: IPTile.State = IPTile.State()) -> TestStore<IPTile.State, IPTile.Action> {
            TestStore(initial: state, reduce: IPTile.Reducer(dependencies: spy.makeDependencies()).reduce)
        }

        @Test("Appearing reads the current addresses, then follows their updates")
        func appearing() async throws {
            let sut = makeStore()
            let publicOnly = IPTile.Addresses(publicIP: "203.0.113.24")
            let connected = IPTile.Addresses(publicIP: "203.0.113.24", vpnIP: "198.51.100.7")
            spy.currentAddresses = publicOnly

            sut.send(.onAppear)
            #expect(try #require(await sut.receive()) == .addressesChanged(publicOnly))
            #expect(sut.state.addresses == publicOnly)

            spy.addressUpdates.yield(connected)
            #expect(try #require(await sut.receive()) == .addressesChanged(connected))
            #expect(sut.state.addresses == connected)

            spy.addressUpdates.yield(publicOnly)
            #expect(try #require(await sut.receive()) == .addressesChanged(publicOnly))
            spy.addressUpdates.finish()
            await sut.finish()

            #expect(sut.state.addresses == publicOnly)
        }

        @Test("Losing connectivity clears both addresses")
        func losingConnectivity() async {
            let sut = makeStore(state: IPTile.State(addresses: IPTile.Addresses(publicIP: "203.0.113.24", vpnIP: "198.51.100.7")))

            sut.send(.addressesChanged(IPTile.Addresses()))
            await sut.finish()

            #expect(sut.state.addresses == IPTile.Addresses())
        }
    }
#endif
