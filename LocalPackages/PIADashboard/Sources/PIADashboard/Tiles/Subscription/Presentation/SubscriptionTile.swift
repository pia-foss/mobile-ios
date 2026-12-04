//
//  SubscriptionTile.swift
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
    import Foundation
    import PIALibrary

    /// The tile that shows the user's plan and how long it has left.
    public enum SubscriptionTile {

        public struct Subscription: Equatable, Sendable {
            public var plan: Plan
            public var expirationDate: Date

            public init(plan: Plan, expirationDate: Date) {
                self.plan = plan
                self.expirationDate = expirationDate
            }
        }

        /// What the tile says about the subscription.
        public enum Summary: Equatable, Sendable {
            case expired
            /// A plan without a name of its own (`.other`) shows its expiration date instead.
            case expiresOn(Date)
            case daysLeft(plan: Plan, days: Int)
        }

        public struct State: Equatable {
            /// `nil` until the account info is known.
            public var summary: Summary?

            public init(summary: Summary? = nil) {
                self.summary = summary
            }
        }

        public enum Action: Equatable {
            case onAppear
            case summaryChanged(Summary?)
        }

        public struct Dependencies: Sendable {
            public var currentSubscription: @MainActor () -> Subscription?
            /// Fires whenever the account info is refreshed.
            public var subscriptionUpdates: @MainActor () -> AsyncStream<Void>
            public var now: @MainActor () -> Date

            public init(
                currentSubscription: @MainActor @escaping () -> Subscription?,
                subscriptionUpdates: @MainActor @escaping () -> AsyncStream<Void>,
                now: @MainActor @escaping () -> Date = { Date() }
            ) {
                self.currentSubscription = currentSubscription
                self.subscriptionUpdates = subscriptionUpdates
                self.now = now
            }
        }
    }

    extension SubscriptionTile.Summary {
        init(_ subscription: SubscriptionTile.Subscription, now: Date, calendar: Calendar = .current) {
            guard subscription.expirationDate >= now else {
                self = .expired
                return
            }
            switch subscription.plan {
            case .monthly, .yearly, .trial:
                let days = calendar.dateComponents([.day, .hour], from: now, to: subscription.expirationDate).day ?? 0
                // Counts both today and the last day, as the UIKit tile did.
                self = .daysLeft(plan: subscription.plan, days: days + 2)
            case .other:
                self = .expiresOn(subscription.expirationDate)
            }
        }
    }
#endif
