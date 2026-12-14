//
//  Dashboard.swift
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
    import PIALibrary

    /// The iOS dashboard: the fixed tile on top, then the tiles the user chose, in the order they chose.
    public enum Dashboard {

        public struct State: Equatable {
            public var status: TileStatus
            /// Every reorderable tile, in the user's order.
            public var orderedTiles: [AvailableTiles]
            /// The tiles on the dashboard, in the user's order.
            public var visibleTiles: [AvailableTiles]
            /// The fixed tile that is due, if any. Hidden while editing.
            public var fixedTile: FixedTile?
            public var connection: Connection
            /// The alert to show, if any.
            public var alert: Alert?
            /// The status last reported to the widget, the Live Activity and the tiles; `nil` until the first
            /// update, and again after logging out.
            var reportedStatus: VPNStatus?

            public init(
                status: TileStatus = .normal,
                orderedTiles: [AvailableTiles],
                visibleTiles: [AvailableTiles],
                fixedTile: FixedTile? = nil,
                connection: Connection = Connection(),
                alert: Alert? = nil
            ) {
                self.status = status
                self.orderedTiles = orderedTiles
                self.visibleTiles = visibleTiles
                self.fixedTile = fixedTile
                self.connection = connection
                self.alert = alert
            }

            /// The tiles in the list: all of them while editing, so hidden ones can be shown again.
            public var listedTiles: [AvailableTiles] {
                status == .edit ? orderedTiles : orderedTiles.filter(visibleTiles.contains)
            }

            public var shownFixedTile: FixedTile? {
                status == .edit ? nil : fixedTile
            }

            public var header: Header { connection.header }

            public var connectionButtonStatus: ConnectionButton.Status { connection.buttonStatus }

            public var isAlertPresented: Bool { alert != nil }
        }

        /// The tile above the others. Only one shows at a time.
        public enum FixedTile: Equatable, Sendable {
            case promoOffer(PromoOfferBannerData)
            case message(Message)
            case feedback

            /// The first that is due, in this order: promo offer, message, feedback.
            public init?(promoOffer: PromoOfferBannerData?, message: Message?, isFeedbackDue: Bool) {
                if let promoOffer {
                    self = .promoOffer(promoOffer)
                } else if let message {
                    self = .message(message)
                } else if isFeedbackDue {
                    self = .feedback
                } else {
                    return nil
                }
            }
        }

        public struct Message: Equatable, Sendable {
            public enum Level: Equatable, Sendable {
                case api
                case system
            }

            /// Localized; `$1` marks where the link goes.
            public var text: String
            /// Localized; `nil` when tapping the message does nothing.
            public var link: String?
            public var level: Level

            public init(text: String, link: String? = nil, level: Level) {
                self.text = text
                self.link = link
                self.level = level
            }
        }

        public enum PromoOfferAction: Equatable, Sendable {
            case showDetails
            case dismiss
        }

        public enum MessageAction: Equatable, Sendable {
            case open
            case dismiss
        }

        public enum FeedbackAction: Equatable, Sendable {
            case positive
            case negative
            case dismiss
        }

        public enum Action: Equatable {
            case onAppear
            case menuTapped
            case editTapped
            case doneTapped
            case visibilityToggled(AvailableTiles)
            case tilesMoved(from: IndexSet, to: Int)
            case fixedTileChanged(FixedTile?)
            case feedback(FeedbackAction)
            case promoOffer(PromoOfferAction)
            case message(MessageAction)
            case favoriteServers(FavoriteServersTile.Output)
            case quickConnect(QuickConnectTile.Output)
            case quickSettings(QuickSettingsTile.Output)
            case regionTapped

            // MARK: Connection

            case connectionChanged(Connection)
            case timerTicked(now: Date, connectedSince: Date?)
            case connectButtonTapped
            /// `isBlockedByTrustedNetwork` when the VPN stayed off because Automation trusts this network.
            case connectFinished(succeeded: Bool, isBlockedByTrustedNetwork: Bool)
            case disconnectFinished
            /// A server picked on a tile or in the region list.
            case serverSelected(Server)
            case alertPresented(Alert)
            /// Carries the alert because SwiftUI may report the dismissal before the button's action.
            case alertConfirmed(Alert)
            case alertDismissed
            case settingsChanged
            case account(AccountEvent)
        }

        /// What the dashboard asks its host to do.
        public enum Output: Equatable, Sendable {
            /// The navigation bar's menu button: the host shows or hides the side menu.
            case toggleMenu
            /// A quick setting was switched; the host shows a banner naming it.
            case quickSettings(QuickSettingsTile.Output)
            case showRegionList
            /// The sheet states the offer's terms, and is the only place the purchase can start.
            case showPromoOfferDetails
            /// The account has no email; the host asks for one.
            case showAddEmail
            /// The account logged out: the host goes back to the login screen.
            case showLogin
        }

        public struct Dependencies: Sendable {
            public var orderedTiles: @MainActor () -> [AvailableTiles]
            public var visibleTiles: @MainActor () -> [AvailableTiles]
            public var saveOrderedTiles: @MainActor ([AvailableTiles]) -> Void
            public var saveVisibleTiles: @MainActor ([AvailableTiles]) -> Void
            public var currentFixedTile: @MainActor () -> FixedTile?
            /// Fires whenever the fixed tile may have changed.
            public var fixedTileUpdates: @MainActor () -> AsyncStream<Void>
            public var ratePositive: @MainActor () -> Void
            public var rateNegative: @MainActor () -> Void
            public var dismissFeedback: @MainActor () -> Void
            public var dismissPromoOffer: @MainActor () -> Void
            public var openMessage: @MainActor () -> Void
            public var dismissMessage: @MainActor () -> Void
            /// Builds the Favorite Servers tile's dependencies; the dashboard passes in where the tile's outputs go.
            public var favoriteServers: @MainActor (@escaping @MainActor (FavoriteServersTile.Output) -> Void) -> FavoriteServersTile.Dependencies
            /// Builds the Quick Connect tile's dependencies; the dashboard passes in where the tile's outputs go.
            public var quickConnect: @MainActor (@escaping @MainActor (QuickConnectTile.Output) -> Void) -> QuickConnectTile.Dependencies
            public var connection: ConnectionDependencies
            public var emit: @MainActor (Output) -> Void

            public init(
                orderedTiles: @MainActor @escaping () -> [AvailableTiles],
                visibleTiles: @MainActor @escaping () -> [AvailableTiles],
                saveOrderedTiles: @MainActor @escaping ([AvailableTiles]) -> Void,
                saveVisibleTiles: @MainActor @escaping ([AvailableTiles]) -> Void,
                currentFixedTile: @MainActor @escaping () -> FixedTile?,
                fixedTileUpdates: @MainActor @escaping () -> AsyncStream<Void>,
                ratePositive: @MainActor @escaping () -> Void,
                rateNegative: @MainActor @escaping () -> Void,
                dismissFeedback: @MainActor @escaping () -> Void,
                dismissPromoOffer: @MainActor @escaping () -> Void,
                openMessage: @MainActor @escaping () -> Void,
                dismissMessage: @MainActor @escaping () -> Void,
                favoriteServers: @MainActor @escaping (@escaping @MainActor (FavoriteServersTile.Output) -> Void) -> FavoriteServersTile.Dependencies,
                quickConnect: @MainActor @escaping (@escaping @MainActor (QuickConnectTile.Output) -> Void) -> QuickConnectTile.Dependencies,
                connection: ConnectionDependencies,
                emit: @MainActor @escaping (Output) -> Void
            ) {
                self.orderedTiles = orderedTiles
                self.visibleTiles = visibleTiles
                self.saveOrderedTiles = saveOrderedTiles
                self.saveVisibleTiles = saveVisibleTiles
                self.currentFixedTile = currentFixedTile
                self.fixedTileUpdates = fixedTileUpdates
                self.ratePositive = ratePositive
                self.rateNegative = rateNegative
                self.dismissFeedback = dismissFeedback
                self.dismissPromoOffer = dismissPromoOffer
                self.openMessage = openMessage
                self.dismissMessage = dismissMessage
                self.favoriteServers = favoriteServers
                self.quickConnect = quickConnect
                self.connection = connection
                self.emit = emit
            }
        }
    }
#endif
