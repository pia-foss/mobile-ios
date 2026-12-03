//
//  AvailableTilesDisplayTests.swift
//  PIADashboardTests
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
    import PIALibrary
    import Testing

    @testable import PIADashboard

    struct AvailableTilesDisplayTests {
        @Test("The connection tile is taller, the promo banner sizes itself, the rest are standard")
        func heights() {
            #expect(AvailableTiles.connectionTile.height == 150)
            #expect(AvailableTiles.promoOffer.height == nil)

            let standard: [AvailableTiles] = [
                .region, .quickConnect, .ip, .subscription, .usage, .quickSettings, .favoriteServers,
                .feedback, .messages
            ]
            for tile in standard {
                #expect(tile.height == 116, "\(tile)")
            }
        }

        @Test("Tiles keep the identifiers of the UIKit cells the E2E tests look up")
        func accessibilityIdentifiers() {
            #expect(AvailableTiles.region.accessibilityIdentifier == A11y.Tiles.regionCell)
            #expect(AvailableTiles.quickConnect.accessibilityIdentifier == A11y.Tiles.quickConnectCell)
            #expect(AvailableTiles.ip.accessibilityIdentifier == A11y.Tiles.ipCell)
            #expect(AvailableTiles.subscription.accessibilityIdentifier == A11y.Tiles.subscriptionCell)
            #expect(AvailableTiles.usage.accessibilityIdentifier == A11y.Tiles.usageCell)
            #expect(AvailableTiles.quickSettings.accessibilityIdentifier == A11y.Tiles.quickSettingsCell)
            #expect(AvailableTiles.favoriteServers.accessibilityIdentifier == A11y.Tiles.favoriteServersCell)
            #expect(AvailableTiles.connectionTile.accessibilityIdentifier == A11y.Tiles.connectionCell)
            #expect(AvailableTiles.feedback.accessibilityIdentifier == A11y.Tiles.feedbackCell)
            #expect(AvailableTiles.messages.accessibilityIdentifier == nil)
            #expect(AvailableTiles.promoOffer.accessibilityIdentifier == A11y.Tiles.promoOfferCell)
        }
    }
#endif
