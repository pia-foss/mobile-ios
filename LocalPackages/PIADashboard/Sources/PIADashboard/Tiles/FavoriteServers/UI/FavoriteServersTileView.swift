//
//  FavoriteServersTileView.swift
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

    /// Up to six favorite servers, newest first, each as its flag over its country. Empty slots show a
    /// placeholder.
    public struct FavoriteServersTileView: View {
        @StateObject private var store: FavoriteServersTileStore

        private enum Metrics {
            static let horizontalPadding: CGFloat = 25
            static let verticalPadding: CGFloat = 15
        }

        public init(dependencies: FavoriteServersTile.Dependencies) {
            // Inside the autoclosure, so the Keychain is only read when the store is first made, not on
            // every redraw of the dashboard.
            _store = StateObject(
                wrappedValue: FavoriteServersTileStore(
                    initialState: FavoriteServersTile.State(favorites: dependencies.currentFavorites()),
                    dependencies: dependencies
                )
            )
        }

        init(initialState: FavoriteServersTile.State, dependencies: FavoriteServersTile.Dependencies) {
            _store = StateObject(wrappedValue: FavoriteServersTileStore(initialState: initialState, dependencies: dependencies))
        }

        public var body: some View {
            let favorites = store.state.favorites
            VStack(alignment: .leading, spacing: ServerSlot.Metrics.titleSpacing) {
                Text(L10n.Tiles.Favorite.Servers.title.uppercased())
                    .typography(.caption1, color: .pia.onSurfaceContainerSecondary)

                HStack(alignment: .top, spacing: ServerSlot.Metrics.slotSpacing) {
                    ForEach(0..<FavoriteServersTile.maxServers, id: \.self) { index in
                        slot(index < favorites.count ? favorites[index] : nil)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.verticalPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11y.Tiles.favoriteServers)
            .onAppear { store.send(.onAppear) }
        }

        private func slot(_ favorite: FavoriteServersTile.Favorite?) -> ServerSlot {
            guard let favorite else { return ServerSlot(nil) }
            let model = ServerSlot.Model(
                name: favorite.name,
                country: favorite.country,
                isOffline: favorite.isOffline,
                isDedicated: favorite.isDedicated,
                // Every server here is a favorite: the heart would add nothing.
                isFavorite: false
            )
            return ServerSlot(model) { store.send(.serverTapped(favorite)) }
        }
    }

    #if DEBUG
        extension FavoriteServersTile.Dependencies {
            static func preview(_ favorites: [FavoriteServersTile.Favorite]) -> Self {
                Self(currentFavorites: { favorites }, favoritesUpdates: { AsyncStream { _ in } }, emit: { _ in })
            }
        }

        private struct FavoriteServersTilePreview: View {
            private static func favorite(_ name: String, _ country: String, dipToken: String? = nil, offline: Bool = false) -> FavoriteServersTile.Favorite {
                let server = Server(
                    serial: "",
                    name: name,
                    country: country,
                    hostname: "\(name.lowercased()).example.com",
                    pingAddress: nil,
                    offline: offline,
                    dipToken: dipToken,
                    regionIdentifier: name
                )
                return FavoriteServersTile.Favorite(server)
            }

            private let some = [
                favorite("Germany", "DE"),
                favorite("US East", "US", dipToken: "token"),
                favorite("Japan", "JP", offline: true)
            ]

            private let full = [
                favorite("Germany", "DE"),
                favorite("US East", "US", dipToken: "token"),
                favorite("Japan", "JP", offline: true),
                favorite("France", "FR"),
                favorite("Italy", "IT"),
                favorite("Spain", "ES")
            ]

            var body: some View {
                VStack(spacing: 1) {
                    TileContainer(tile: .favoriteServers) {
                        FavoriteServersTileView(dependencies: .preview([]))
                    }
                    TileContainer(tile: .favoriteServers) {
                        FavoriteServersTileView(dependencies: .preview(some))
                    }
                    TileContainer(tile: .favoriteServers) {
                        FavoriteServersTileView(dependencies: .preview(full))
                    }
                    TileContainer(tile: .favoriteServers, status: .edit) {
                        FavoriteServersTileView(dependencies: .preview(full))
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color.pia.outline)
            }
        }

        #Preview("Light") {
            FavoriteServersTilePreview()
        }

        #Preview("Dark") {
            FavoriteServersTilePreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
