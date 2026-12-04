//
//  UsageTileStoreTests.swift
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
    final class UsageTileDependencySpy {
        var traffic = UsageTile.Traffic.zero
        private(set) var trafficRequests = 0

        /// Each `yield()` is one usage update. Buffered, so a test can yield before the stream effect
        /// starts listening.
        let trafficUpdates: AsyncStream<Void>.Continuation
        private let trafficUpdateStream: AsyncStream<Void>

        init() {
            (trafficUpdateStream, trafficUpdates) = AsyncStream.makeStream()
        }

        func makeDependencies() -> UsageTile.Dependencies {
            .init(
                traffic: { [self] in
                    trafficRequests += 1
                    return traffic
                },
                trafficUpdates: { [trafficUpdateStream] in trafficUpdateStream }
            )
        }
    }

    @MainActor
    struct UsageTileStoreTests {

        private let spy = UsageTileDependencySpy()

        private func makeStore(state: UsageTile.State = UsageTile.State()) -> TestStore<UsageTile.State, UsageTile.Action> {
            TestStore(initial: state, reduce: UsageTile.Reducer(dependencies: spy.makeDependencies()).reduce)
        }

        @Test("Appearing loads the traffic, then reloads it on every usage update")
        func appearing() async throws {
            let sut = makeStore()
            let early = UsageTile.Traffic(downloaded: 2_048, uploaded: 512)
            let later = UsageTile.Traffic(downloaded: 4_096, uploaded: 1_024)
            spy.traffic = early

            sut.send(.onAppear)
            #expect(try #require(await sut.receive()) == .trafficLoaded(early))
            #expect(sut.state.traffic == early)

            spy.traffic = later
            spy.trafficUpdates.yield()
            #expect(try #require(await sut.receive()) == .trafficLoaded(later))
            #expect(sut.state.traffic == later)

            spy.traffic = .zero
            spy.trafficUpdates.yield()
            #expect(try #require(await sut.receive()) == .trafficLoaded(.zero))
            spy.trafficUpdates.finish()
            await sut.finish()

            #expect(sut.state.traffic == .zero)
            #expect(spy.trafficRequests == 3)
        }
    }
#endif
