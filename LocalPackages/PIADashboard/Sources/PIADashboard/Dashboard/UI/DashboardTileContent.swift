//
//  DashboardTileContent.swift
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
    import PIADesignSystem
    import PIALibrary
    import SwiftUI

    /// What each reorderable tile draws inside its `TileContainer`.
    ///
    /// A migrated tile replaces its placeholder here. Fixed tiles are drawn by `DashboardView`.
    struct DashboardTileContent: View {
        let tile: AvailableTiles
        /// Builds the Favorite Servers tile's dependencies; only called for that tile.
        let favoriteServers: @MainActor () -> FavoriteServersTile.Dependencies
        /// Builds the Quick Connect tile's dependencies; only called for that tile.
        let quickConnect: @MainActor () -> QuickConnectTile.Dependencies
        let send: @MainActor (Dashboard.Action) -> Void

        var body: some View {
            switch tile {
            case .connectionTile:
                ConnectionTileView(dependencies: .live)
            case .favoriteServers:
                FavoriteServersTileView(dependencies: favoriteServers())
            case .ip:
                IPTileView(dependencies: .live)
            case .quickConnect:
                QuickConnectTileView(dependencies: quickConnect())
            case .quickSettings:
                QuickSettingsTileView(dependencies: .live(emit: { send(.quickSettings($0)) }))
            case .region:
                RegionTileView(dependencies: .live(openRegionList: { send(.regionTapped) }))
            case .subscription:
                SubscriptionTileView(dependencies: .live)
            case .usage:
                UsageTileView(dependencies: .live)
            default:
                Text(String(describing: tile))
                    .typography(.caption1, color: .pia.onSurfaceContainerSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
#endif
