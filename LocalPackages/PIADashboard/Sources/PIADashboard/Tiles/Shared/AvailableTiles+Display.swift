//
//  AvailableTiles+Display.swift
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
    import CoreGraphics
    import PIAAccessibility
    import PIALibrary

    extension AvailableTiles {
        private enum Metrics {
            static let standardHeight: CGFloat = 116
            /// The connection tile lists more details than the others.
            static let connectionTileHeight: CGFloat = 150
        }

        /// The tile's fixed height, or `nil` when it sizes itself to its content (the promo offer banner
        /// grows with Dynamic Type).
        var height: CGFloat? {
            switch self {
            case .connectionTile: Metrics.connectionTileHeight
            case .promoOffer: nil
            default: Metrics.standardHeight
            }
        }

        /// The identifier UI tests find the tile's row by, kept from the former cells so the E2E tests
        /// keep working.
        var accessibilityIdentifier: String? {
            switch self {
            case .region: A11y.Tiles.regionCell
            case .quickConnect: A11y.Tiles.quickConnectCell
            case .ip: A11y.Tiles.ipCell
            case .subscription: A11y.Tiles.subscriptionCell
            case .usage: A11y.Tiles.usageCell
            case .quickSettings: A11y.Tiles.quickSettingsCell
            case .favoriteServers: A11y.Tiles.favoriteServersCell
            case .connectionTile: A11y.Tiles.connectionCell
            case .feedback: A11y.Tiles.feedbackCell
            case .messages: nil
            case .promoOffer: A11y.Tiles.promoOfferCell
            }
        }
    }
#endif
