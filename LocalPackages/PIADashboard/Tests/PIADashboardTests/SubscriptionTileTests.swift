//
//  SubscriptionTileTests.swift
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
    import Foundation
    import PIALibrary
    import Testing

    @testable import PIADashboard

    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let day: TimeInterval = 86_400

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    struct SubscriptionTileSummaryTests {

        @Test(
            "Named plans count today and the last day as days left",
            arguments: [
                (Plan.monthly, 10 * day, 12),
                (.yearly, 300 * day + 3_600, 302),
                (.trial, 2 * 3_600, 2)
            ])
        func daysLeft(plan: Plan, timeLeft: TimeInterval, days: Int) {
            let subscription = SubscriptionTile.Subscription(plan: plan, expirationDate: now + timeLeft)

            #expect(SubscriptionTile.Summary(subscription, now: now, calendar: utc) == .daysLeft(plan: plan, days: days))
        }

        @Test("A plan without a name shows its expiration date")
        func otherPlan() {
            let expiration = now + 30 * day
            let subscription = SubscriptionTile.Subscription(plan: .other, expirationDate: expiration)

            #expect(SubscriptionTile.Summary(subscription, now: now, calendar: utc) == .expiresOn(expiration))
        }

        @Test("Any plan past its expiration date has expired", arguments: [Plan.monthly, .yearly, .trial, .other])
        func expired(plan: Plan) {
            let subscription = SubscriptionTile.Subscription(plan: plan, expirationDate: now - 1)

            #expect(SubscriptionTile.Summary(subscription, now: now, calendar: utc) == .expired)
        }
    }

    @MainActor
    final class SubscriptionTileDependencySpy {
        var subscription: SubscriptionTile.Subscription?

        /// Each `yield()` is one account refresh. Buffered, so a test can yield before the stream
        /// effect starts listening.
        let subscriptionUpdates: AsyncStream<Void>.Continuation
        private let subscriptionUpdateStream: AsyncStream<Void>

        init() {
            (subscriptionUpdateStream, subscriptionUpdates) = AsyncStream.makeStream()
        }

        func makeDependencies() -> SubscriptionTile.Dependencies {
            .init(
                currentSubscription: { [self] in subscription },
                subscriptionUpdates: { [subscriptionUpdateStream] in subscriptionUpdateStream },
                now: { now }
            )
        }
    }

    @MainActor
    struct SubscriptionTileStoreTests {

        private let spy = SubscriptionTileDependencySpy()

        private func makeStore() -> TestStore<SubscriptionTile.State, SubscriptionTile.Action> {
            TestStore(initial: SubscriptionTile.State(), reduce: SubscriptionTile.Reducer(dependencies: spy.makeDependencies()).reduce)
        }

        @Test("Appearing reads the subscription, then follows account refreshes")
        func appearing() async throws {
            let sut = makeStore()

            sut.send(.onAppear)
            #expect(try #require(await sut.receive()) == .summaryChanged(nil))
            #expect(sut.state.summary == nil)

            spy.subscription = SubscriptionTile.Subscription(plan: .monthly, expirationDate: now - day)
            spy.subscriptionUpdates.yield()
            #expect(try #require(await sut.receive()) == .summaryChanged(.expired))

            spy.subscription = SubscriptionTile.Subscription(plan: .other, expirationDate: now + day)
            spy.subscriptionUpdates.yield()
            #expect(try #require(await sut.receive()) == .summaryChanged(.expiresOn(now + day)))
            spy.subscriptionUpdates.finish()
            await sut.finish()

            #expect(sut.state.summary == .expiresOn(now + day))
        }
    }
#endif
