//
//  QuickConnectTile+Live.swift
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

    extension QuickConnectTile.Dependencies {

        /// - Parameters:
        ///   - favorites: The app's shared favorites, so the hearts follow changes made in the region list.
        ///   - showGeoServers: The app's "Show Geo-located Regions" setting.
        ///   - dedicatedIPs: The address each dedicated IP token had when it was added, by token
        ///     (`AppPreferences.dedicatedTokenIPReleation`).
        ///   - emit: Where the tile's outputs go.
        @MainActor
        public static func live(
            favorites: any FavoriteRegionUseCaseType & Sendable,
            showGeoServers: @MainActor @escaping () -> Bool,
            dedicatedIPs: @MainActor @escaping () -> [String: String],
            emit: @MainActor @escaping (QuickConnectTile.Output) -> Void
        ) -> Self {
            Self(
                currentEntries: {
                    let serverProvider = Client.providers.serverProvider
                    return QuickConnectTile.entries(
                        historical: serverProvider.historicalServers,
                        current: serverProvider.currentServers,
                        dipTokens: serverProvider.dipTokens,
                        dedicatedIPs: dedicatedIPs(),
                        favoriteIdentifiers: favorites.favoriteIdentifiers,
                        showGeoServers: showGeoServers(),
                        pingTime: { $0.pingTime },
                        ipAddress: { $0.bestAddress()?.ip }
                    )
                },
                entriesUpdates: {
                    let names: [Notification.Name] = [
                        .PIAServerHasBeenUpdated,
                        .PIADaemonsDidPingServers
                    ]
                    // A burst of notifications needs only one more read.
                    return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
                        var tasks = names.map { name in
                            Task {
                                for await _ in NotificationCenter.default.notifications(named: name) {
                                    continuation.yield()
                                }
                            }
                        }
                        // The publisher replays the current favorites on subscribing, which the tile already read.
                        tasks.append(
                            Task {
                                for await _ in favorites.favoriteIdentifiersPublisher.dropFirst().values {
                                    continuation.yield()
                                }
                            }
                        )
                        continuation.onTermination = { [tasks] _ in tasks.forEach { $0.cancel() } }
                    }
                },
                emit: emit
            )
        }
    }
#endif
