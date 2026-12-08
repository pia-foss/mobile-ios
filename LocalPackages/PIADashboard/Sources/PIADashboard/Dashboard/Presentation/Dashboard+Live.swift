//
//  Dashboard+Live.swift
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
    import PIAFavorites
    import PIALibrary

    extension Dashboard {
        /// The feedback tile's behaviour, which lives in the app's rating manager.
        public struct Feedback: Sendable {
            public var isDue: @MainActor () -> Bool
            public var ratePositive: @MainActor () -> Void
            public var rateNegative: @MainActor () -> Void
            public var dismiss: @MainActor () -> Void

            public init(
                isDue: @MainActor @escaping () -> Bool,
                ratePositive: @MainActor @escaping () -> Void,
                rateNegative: @MainActor @escaping () -> Void,
                dismiss: @MainActor @escaping () -> Void
            ) {
                self.isDue = isDue
                self.ratePositive = ratePositive
                self.rateNegative = rateNegative
                self.dismiss = dismiss
            }
        }
    }

    extension Dashboard.Dependencies {

        @MainActor
        public static func live(
            tileProvider: TileProvider,
            feedback: Dashboard.Feedback,
            favorites: any FavoriteRegionUseCaseType & Sendable,
            showGeoServers: @MainActor @escaping () -> Bool,
            emit: @MainActor @escaping (Dashboard.Output) -> Void
        ) -> Self {
            Self(
                orderedTiles: { tileProvider.orderedTiles },
                visibleTiles: { tileProvider.visibleTiles },
                saveOrderedTiles: { tileProvider.orderedTiles = $0 },
                saveVisibleTiles: { tileProvider.visibleTiles = $0 },
                currentFixedTile: { feedback.isDue() ? .feedback : nil },
                fixedTileUpdates: {
                    AsyncStream { continuation in
                        let task = Task {
                            for await _ in NotificationCenter.default.notifications(named: .PIAUpdateFixedTiles) {
                                continuation.yield()
                            }
                        }
                        continuation.onTermination = { _ in task.cancel() }
                    }
                },
                ratePositive: feedback.ratePositive,
                rateNegative: feedback.rateNegative,
                dismissFeedback: feedback.dismiss,
                favoriteServers: { tileEmit in
                    FavoriteServersTile.Dependencies.live(favorites: favorites, showGeoServers: showGeoServers, emit: tileEmit)
                },
                emit: emit
            )
        }
    }
#endif
