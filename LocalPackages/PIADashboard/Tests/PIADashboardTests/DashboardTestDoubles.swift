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

        // MARK: Connection

        enum ConnectionCall: Equatable {
            case connect
            case disconnect
            case connectTo(Server)
            case disableAutomation
            case reconnect
            case reinstall
            case statusDidChange(VPNStatus)
            case refreshUsage
            case wait(TimeInterval)
            case handleConnectionError
            case updateWidget(VPNStatus?)
            case saveWidgetConnectionDetails
            case updateLiveActivity
            case endLiveActivity
            case widgetLoggedOut
            case refreshAccount
        }

        var isLoggedIn = true
        var vpnStatus: VPNStatus = .disconnected
        var isTrustedNetwork = false
        var connectedSince: Date?
        var now = Date(timeIntervalSince1970: 1_000)
        var connectSucceeds = true
        /// The status the VPN reports once `connect` returns; unchanged when `nil`.
        var statusAfterConnect: VPNStatus?
        /// The status the VPN reports once `disconnect` returns.
        var statusAfterDisconnect: VPNStatus = .disconnected
        var displayedServer = makeServer("Automatic")
        var showsChangeLocationAlert = false
        /// Every connection dependency called, in order.
        private(set) var connectionCalls: [ConnectionCall] = []
        /// When set, account refreshes don't finish until `answerPendingAccountRefreshes()`.
        var withholdsAccountRefresh = false
        private var pendingAccountRefreshes: [CheckedContinuation<Void, Never>] = []
        /// Yields on every usage refresh.
        let usageRefreshes: AsyncStream<Void>
        private let usageRefreshesContinuation: AsyncStream<Void>.Continuation

        // Buffered, so a test can yield before the stream effect starts listening.
        let connectionUpdates: AsyncStream<Void>.Continuation
        let ticks: AsyncStream<Void>.Continuation
        let settingsChanges: AsyncStream<Void>.Continuation
        let tunnelStateChanges: AsyncStream<Void>.Continuation
        let accountEvents: AsyncStream<Dashboard.AccountEvent>.Continuation
        let serverSelections: AsyncStream<Server>.Continuation
        private let connectionUpdateStream: AsyncStream<Void>
        private let tickStream: AsyncStream<Void>
        private let settingsChangeStream: AsyncStream<Void>
        private let tunnelStateChangeStream: AsyncStream<Void>
        private let accountEventStream: AsyncStream<Dashboard.AccountEvent>
        private let serverSelectionStream: AsyncStream<Server>

        init() {
            (usageRefreshes, usageRefreshesContinuation) = AsyncStream.makeStream()
            (fixedTileUpdateStream, fixedTileUpdates) = AsyncStream.makeStream()
            (connectionUpdateStream, connectionUpdates) = AsyncStream.makeStream()
            (tickStream, ticks) = AsyncStream.makeStream()
            (settingsChangeStream, settingsChanges) = AsyncStream.makeStream()
            (tunnelStateChangeStream, tunnelStateChanges) = AsyncStream.makeStream()
            (accountEventStream, accountEvents) = AsyncStream.makeStream()
            (serverSelectionStream, serverSelections) = AsyncStream.makeStream()
        }

        func answerPendingAccountRefreshes() {
            pendingAccountRefreshes.forEach { $0.resume() }
            pendingAccountRefreshes = []
        }

        func count(of call: ConnectionCall) -> Int {
            connectionCalls.filter { $0 == call }.count
        }

        func makeConnectionDependencies() -> Dashboard.ConnectionDependencies {
            .init(
                isLoggedIn: { [self] in isLoggedIn },
                vpnStatus: { [self] in vpnStatus },
                isTrustedNetwork: { [self] in isTrustedNetwork },
                connectedSince: { [self] in connectedSince },
                now: { [self] in now },
                connectionUpdates: { [connectionUpdateStream] in connectionUpdateStream },
                ticks: { [tickStream] in tickStream },
                connect: { [self] in
                    connectionCalls.append(.connect)
                    if let statusAfterConnect {
                        vpnStatus = statusAfterConnect
                    }
                    return connectSucceeds
                },
                disconnect: { [self] in
                    connectionCalls.append(.disconnect)
                    vpnStatus = statusAfterDisconnect
                },
                displayedServer: { [self] in displayedServer },
                showsChangeLocationAlert: { [self] in showsChangeLocationAlert },
                connectTo: { [self] in connectionCalls.append(.connectTo($0)) },
                disableAutomation: { [self] in connectionCalls.append(.disableAutomation) },
                reconnect: { [self] in connectionCalls.append(.reconnect) },
                reinstall: { [self] in connectionCalls.append(.reinstall) },
                settingsChanges: { [settingsChangeStream] in settingsChangeStream },
                statusDidChange: { [self] in connectionCalls.append(.statusDidChange($0)) },
                refreshUsage: { [self] in
                    connectionCalls.append(.refreshUsage)
                    usageRefreshesContinuation.yield()
                },
                wait: { [self] in connectionCalls.append(.wait($0)) },
                handleConnectionError: { [self] in connectionCalls.append(.handleConnectionError) },
                updateWidget: { [self] in connectionCalls.append(.updateWidget($0)) },
                tunnelStateChanges: { [tunnelStateChangeStream] in tunnelStateChangeStream },
                saveWidgetConnectionDetails: { [self] in connectionCalls.append(.saveWidgetConnectionDetails) },
                updateLiveActivity: { [self] in connectionCalls.append(.updateLiveActivity) },
                endLiveActivity: { [self] in connectionCalls.append(.endLiveActivity) },
                widgetLoggedOut: { [self] in connectionCalls.append(.widgetLoggedOut) },
                accountEvents: { [accountEventStream] in accountEventStream },
                refreshAccount: { [self] in
                    connectionCalls.append(.refreshAccount)
                    guard withholdsAccountRefresh else { return }
                    await withCheckedContinuation { pendingAccountRefreshes.append($0) }
                },
                serverSelections: { [serverSelectionStream] in serverSelectionStream }
            )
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
                connection: makeConnectionDependencies(),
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
