//
//  DashboardTestDoubles.swift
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
    import Foundation
    import PIALibrary

    @testable import PIADashboard

    @MainActor
    final class DashboardDependencySpy {
        var orderedTiles: [AvailableTiles] = [.region, .quickConnect, .ip, .usage]
        var visibleTiles: [AvailableTiles] = [.region, .ip]
        var fixedTile: Dashboard.FixedTile?
        private(set) var savedOrderedTiles: [[AvailableTiles]] = []
        private(set) var savedVisibleTiles: [[AvailableTiles]] = []
        private(set) var feedbackCalls: [Dashboard.FeedbackAction] = []
        private(set) var promoOfferDismissals = 0
        private(set) var messageCalls: [Dashboard.MessageAction] = []
        private(set) var emittedOutputs: [Dashboard.Output] = []

        /// Each `yield()` is one fixed tile update. Buffered, so a test can yield before the stream
        /// effect starts listening.
        let fixedTileUpdates: AsyncStream<Void>.Continuation
        private let fixedTileUpdateStream: AsyncStream<Void>

        init() {
            (fixedTileUpdateStream, fixedTileUpdates) = AsyncStream.makeStream()
        }

        func makeDependencies() -> Dashboard.Dependencies {
            .init(
                orderedTiles: { [self] in orderedTiles },
                visibleTiles: { [self] in visibleTiles },
                saveOrderedTiles: { [self] in savedOrderedTiles.append($0) },
                saveVisibleTiles: { [self] in savedVisibleTiles.append($0) },
                currentFixedTile: { [self] in fixedTile },
                fixedTileUpdates: { [fixedTileUpdateStream] in fixedTileUpdateStream },
                ratePositive: { [self] in feedbackCalls.append(.positive) },
                rateNegative: { [self] in feedbackCalls.append(.negative) },
                dismissFeedback: { [self] in feedbackCalls.append(.dismiss) },
                dismissPromoOffer: { [self] in promoOfferDismissals += 1 },
                openMessage: { [self] in messageCalls.append(.open) },
                dismissMessage: { [self] in messageCalls.append(.dismiss) },
                favoriteServers: { emit in
                    .init(currentFavorites: { [] }, favoritesUpdates: { AsyncStream { _ in } }, emit: emit)
                },
                quickConnect: { emit in
                    .init(currentEntries: { [] }, entriesUpdates: { AsyncStream { _ in } }, emit: emit)
                },
                emit: { [self] in emittedOutputs.append($0) }
            )
        }
    }

    /// A server whose identifier is its lowercased name.
    func makeServer(
        _ name: String,
        country: String = "US",
        geo: Bool = false,
        offline: Bool = false,
        dipToken: String? = nil
    ) -> Server {
        Server(
            serial: "",
            name: name,
            country: country,
            hostname: "\(name.lowercased()).example.com",
            pingAddress: nil,
            geo: geo,
            offline: offline,
            dipToken: dipToken,
            regionIdentifier: name.lowercased()
        )
    }
#endif
