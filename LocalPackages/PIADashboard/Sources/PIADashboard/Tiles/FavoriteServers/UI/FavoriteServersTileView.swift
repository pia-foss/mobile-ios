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
    import PIAAssetsFlags
    import PIAAssetsMobile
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
            static let titleSpacing: CGFloat = 8
            static let slotSpacing: CGFloat = 8
            static let labelSpacing: CGFloat = 4
            static let flagSize: CGFloat = 40
            static let badgeSize: CGFloat = 12
            static let onlineOpacity: CGFloat = 0.7
            static let offlineOpacity: CGFloat = 0.3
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
            VStack(alignment: .leading, spacing: Metrics.titleSpacing) {
                Text(L10n.Tiles.Favorite.Servers.title.uppercased())
                    .typography(.caption1, color: .pia.onSurfaceContainerSecondary)

                HStack(alignment: .top, spacing: Metrics.slotSpacing) {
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

        @ViewBuilder
        private func slot(_ favorite: FavoriteServersTile.Favorite?) -> some View {
            if let favorite {
                Button {
                    store.send(.serverTapped(favorite))
                } label: {
                    VStack(spacing: Metrics.labelSpacing) {
                        flag(favorite)
                        Text(favorite.country.uppercased())
                            .typography(.caption1, color: .pia.onSurface)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(FlagButtonStyle(isOffline: favorite.isOffline))
                .disabled(favorite.isOffline)
                .accessibilityLabel(favorite.name)
            } else {
                VStack(spacing: Metrics.labelSpacing) {
                    circle(Image(decorative: Asset.Piax.Tiles.quickConnectPlaceholder))
                    // Keeps the flags of empty and filled slots on one line.
                    Text(" ")
                        .typography(.caption1, color: .pia.onSurface)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.Global.empty)
            }
        }

        private func flag(_ favorite: FavoriteServersTile.Favorite) -> some View {
            circle(Flag.swiftUIImage(forCountry: favorite.country) ?? Image(decorative: Asset.Piax.Tiles.quickConnectPlaceholder))
                .overlay(alignment: .topTrailing) {
                    if favorite.isDedicated {
                        Image(decorative: Asset.dipBadge)
                            .resizable()
                            .frame(width: Metrics.badgeSize, height: Metrics.badgeSize)
                    }
                }
        }

        private func circle(_ image: Image) -> some View {
            image
                .resizable()
                .scaledToFill()
                .frame(width: Metrics.flagSize, height: Metrics.flagSize)
                .clipShape(Circle())
        }

        /// Dimmed flags, brought to full colour while pressed, as the UIKit tile did.
        private struct FlagButtonStyle: ButtonStyle {
            let isOffline: Bool

            func makeBody(configuration: Configuration) -> some View {
                configuration.label
                    .opacity(isOffline ? Metrics.offlineOpacity : configuration.isPressed ? 1 : Metrics.onlineOpacity)
            }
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
