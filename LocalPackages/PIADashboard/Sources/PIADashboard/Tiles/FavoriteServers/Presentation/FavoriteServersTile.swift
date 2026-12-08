//
//  FavoriteServersTile.swift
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

    /// The tile that lists the most recent favorite servers; tapping one asks the dashboard to switch to it.
    public enum FavoriteServersTile {

        /// The tile has room for this many servers.
        public static let maxServers = 6

        public struct Favorite: Equatable, Sendable, Identifiable {
            public let server: Server
            public let name: String
            public let country: String
            public let isOffline: Bool
            public let isDedicated: Bool

            /// Kept apart from `server`, whose equality only compares its identifier and DIP token, so the
            /// tile redraws when a server goes offline.
            public init(_ server: Server) {
                self.server = server
                self.name = server.name
                self.country = server.country
                self.isOffline = server.offline
                self.isDedicated = server.dipToken != nil
            }

            public var id: String { server.favoriteKey }
        }

        public struct State: Equatable {
            public var favorites: [Favorite]

            public init(favorites: [Favorite]) {
                self.favorites = favorites
            }
        }

        public enum Action: Equatable {
            case onAppear
            case favoritesChanged([Favorite])
            case serverTapped(Favorite)
        }

        /// What the tile asks the dashboard to do.
        public enum Output: Equatable, Sendable {
            /// The dashboard decides whether to connect to it, ask first or ignore it.
            case selectServer(Server)
        }

        public struct Dependencies: Sendable {
            public var currentFavorites: @MainActor () -> [Favorite]
            /// Fires whenever the favorites, the server list or the pings change.
            public var favoritesUpdates: @MainActor () -> AsyncStream<Void>
            public var emit: @MainActor (Output) -> Void

            public init(
                currentFavorites: @MainActor @escaping () -> [Favorite],
                favoritesUpdates: @MainActor @escaping () -> AsyncStream<Void>,
                emit: @MainActor @escaping (Output) -> Void
            ) {
                self.currentFavorites = currentFavorites
                self.favoritesUpdates = favoritesUpdates
                self.emit = emit
            }
        }
    }

    extension FavoriteServersTile {
        /// The favorites the tile shows, most recently added first.
        ///
        /// - Parameters:
        ///   - identifiers: The stored favorite keys, oldest first (`FavoriteRegionUseCaseType.favoriteIdentifiers`).
        ///   - servers: Every server, dedicated IPs included.
        ///   - showGeoServers: Whether geo-located servers are shown; they are skipped otherwise.
        static func favorites(identifiers: [String], servers: [Server], showGeoServers: Bool) -> [Favorite] {
            var seen = Set<String>()
            let uniqueIdentifiers = identifiers.filter { seen.insert($0).inserted }
            let favorites = uniqueIdentifiers.reversed().flatMap { identifier in
                servers
                    .filter { $0.favoriteKey == identifier }
                    .filter { showGeoServers || !$0.geo }
            }
            return favorites.prefix(maxServers).map(Favorite.init)
        }
    }
#endif
