//
//  SubscriptionTileView.swift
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
    import PIAAccessibility
    import PIADesignSystem
    import PIALibrary
    import PIALocalizations
    import SwiftUI

    /// The user's plan and the days it has left, with the plan's name standing out.
    public struct SubscriptionTileView: View {
        @StateObject private var store: SubscriptionTileStore

        private enum Metrics {
            static let padding: CGFloat = 25
        }

        public init(dependencies: SubscriptionTile.Dependencies) {
            self.init(
                initialState: SubscriptionTile.State(summary: SubscriptionTile.currentSummary(dependencies)),
                dependencies: dependencies
            )
        }

        init(initialState: SubscriptionTile.State, dependencies: SubscriptionTile.Dependencies) {
            _store = StateObject(wrappedValue: SubscriptionTileStore(initialState: initialState, dependencies: dependencies))
        }

        public var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.Tiles.Subscription.title.uppercased())
                    .typography(.caption1, color: .pia.onSurfaceContainerSecondary)

                Spacer(minLength: PIASpacing.s4)

                summaryText
                    .typography(.body2, color: .pia.onSurfaceContainerSecondary)
            }
            .padding(Metrics.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11y.Tiles.subscription)
            .onAppear { store.send(.onAppear) }
        }

        private var summaryText: Text {
            switch store.state.summary {
            case nil:
                Text(verbatim: "")
            case .expired:
                Text(L10n.Account.ExpiryDate.expired)
            case .expiresOn(let date):
                Text(L10n.Account.ExpiryDate.information(date.formatted(date: .long, time: .omitted)))
            case .daysLeft(let plan, let days):
                Text(plan.tileName).foregroundColor(.pia.onSurface)
                    + Text(verbatim: " " + L10n.Tiles.Subscription.Days.left(days))
            }
        }
    }

    extension Plan {
        fileprivate var tileName: String {
            switch self {
            case .trial: L10n.Tiles.Subscription.trial
            case .monthly: L10n.Tiles.Subscription.monthly
            case .yearly: L10n.Tiles.Subscription.yearly
            case .other: ""
            }
        }
    }

    #if DEBUG
        extension SubscriptionTile.Dependencies {
            static func preview(_ plan: Plan, daysFromNow days: Int) -> Self {
                let subscription = SubscriptionTile.Subscription(
                    plan: plan,
                    expirationDate: Date().addingTimeInterval(TimeInterval(days) * 86_400)
                )
                return Self(currentSubscription: { subscription }, subscriptionUpdates: { AsyncStream { _ in } })
            }
        }

        private struct SubscriptionTilePreview: View {
            private let subscriptions: [(plan: Plan, days: Int)] = [
                (.monthly, 21), (.yearly, 340), (.trial, 5), (.other, 60), (.monthly, -3)
            ]

            var body: some View {
                VStack(spacing: 1) {
                    ForEach(subscriptions.indices, id: \.self) { index in
                        TileContainer(tile: .subscription) {
                            SubscriptionTileView(
                                dependencies: .preview(subscriptions[index].plan, daysFromNow: subscriptions[index].days)
                            )
                        }
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color.pia.outline)
            }
        }

        #Preview("Light") {
            SubscriptionTilePreview()
        }

        #Preview("Dark") {
            SubscriptionTilePreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
