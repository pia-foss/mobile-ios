//
//  SubscriptionTile+Live.swift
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

    extension SubscriptionTile.Dependencies {

        @MainActor
        public static var live: Self {
            Self(
                currentSubscription: {
                    Client.providers.accountProvider.currentUser?.info.map {
                        SubscriptionTile.Subscription(plan: $0.plan, expirationDate: $0.expirationDate)
                    }
                },
                subscriptionUpdates: {
                    AsyncStream { continuation in
                        let task = Task {
                            for await _ in NotificationCenter.default.notifications(named: .PIAAccountDidRefresh) {
                                continuation.yield()
                            }
                        }
                        continuation.onTermination = { _ in task.cancel() }
                    }
                }
            )
        }
    }
#endif
