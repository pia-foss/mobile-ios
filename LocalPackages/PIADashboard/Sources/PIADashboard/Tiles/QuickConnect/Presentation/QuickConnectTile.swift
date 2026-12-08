//
//  QuickConnectTile.swift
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

    /// The tile that lists the servers the user connected to most recently, filled up with the fastest
    /// others; tapping one asks the dashboard to switch to it.
    public enum QuickConnectTile {

        /// The tile has room for this many servers.
        public static let maxServers = 6

        public struct Entry: Equatable, Sendable {
            public let server: Server
            public let name: String
            public let country: String
            public let isOffline: Bool
            public let isDedicated: Bool
            /// Shows the green heart.
            public let isFavorite: Bool

            /// Kept apart from `server`, whose equality only compares its identifier and DIP token, so the
            /// tile redraws when a server goes offline.
            public init(_ server: Server, isFavorite: Bool) {
                self.server = server
                self.name = server.name
                self.country = server.country
                self.isOffline = server.offline
                self.isDedicated = server.dipToken != nil
                self.isFavorite = isFavorite
            }
        }

        public struct State: Equatable {
            public var entries: [Entry]

            public init(entries: [Entry]) {
                self.entries = entries
            }
        }

        public enum Action: Equatable {
            case onAppear
            case entriesChanged([Entry])
            case serverTapped(Entry)
        }

        /// What the tile asks the dashboard to do.
        public enum Output: Equatable, Sendable {
            /// The dashboard decides whether to connect to it, ask first or ignore it.
            case selectServer(Server)
        }

        public struct Dependencies: Sendable {
            public var currentEntries: @MainActor () -> [Entry]
            /// Fires whenever the recent servers, the server list, the pings or the favorites change.
            public var entriesUpdates: @MainActor () -> AsyncStream<Void>
            public var emit: @MainActor (Output) -> Void

            public init(
                currentEntries: @MainActor @escaping () -> [Entry],
                entriesUpdates: @MainActor @escaping () -> AsyncStream<Void>,
                emit: @MainActor @escaping (Output) -> Void
            ) {
                self.currentEntries = currentEntries
                self.entriesUpdates = entriesUpdates
                self.emit = emit
            }
        }
    }

    extension QuickConnectTile {
        /// The servers the tile shows: the recent ones, newest first, then the fastest others, one per
        /// country.
        ///
        /// - Parameters:
        ///   - historical: The servers connected to, oldest first (`ServerProvider.historicalServers`).
        ///   - current: Every server, dedicated IPs included.
        ///   - dipTokens: The account's dedicated IP tokens; `nil` when it has none.
        ///   - dedicatedIPs: The address each dedicated IP token had when it was added, by token.
        ///   - favoriteIdentifiers: The stored favorite keys (`FavoriteRegionUseCaseType.favoriteIdentifiers`).
        ///   - showGeoServers: Whether geo-located servers are shown; they are skipped otherwise.
        ///   - pingTime: A server's latest ping, in milliseconds.
        ///   - ipAddress: The address a server would be reached at.
        static func entries(
            historical: [Server],
            current: [Server],
            dipTokens: [String]?,
            dedicatedIPs: [String: String],
            favoriteIdentifiers: [String],
            showGeoServers: Bool,
            pingTime: (Server) -> Int?,
            ipAddress: (Server) -> String?
        ) -> [Entry] {
            let recent = historical.filter { server in
                guard showGeoServers || !server.geo else { return false }
                guard let dipToken = server.dipToken else { return true }
                // A dedicated IP stays while the account still has it, at the address it was added with.
                guard dipTokens?.contains(dipToken) == true else { return false }
                guard let address = dedicatedIPs[dipToken] else { return true }
                return address == ipAddress(server)
            }

            // Servers that never answered a ping go last.
            let unknownPing = 1000
            var seen = Set<String>()
            let fastest =
                current
                .filter { showGeoServers || !$0.geo }
                .filter { !recent.contains($0) }
                .sorted { (pingTime($0) ?? unknownPing) < (pingTime($1) ?? unknownPing) }
                .filter { seen.insert("\($0.country)|\($0.dipToken ?? "")").inserted }

            let favorites = Set(favoriteIdentifiers)
            return (recent.reversed() + fastest)
                .prefix(maxServers)
                .map { Entry($0, isFavorite: favorites.contains($0.favoriteKey)) }
        }
    }
#endif
