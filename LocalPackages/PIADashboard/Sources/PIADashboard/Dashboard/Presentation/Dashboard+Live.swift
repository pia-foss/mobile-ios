//
//  Dashboard+Live.swift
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
    import UIKit

    private let log = PIALogger.logger(for: Dashboard.self)

    extension Dashboard {
        /// The feedback tile's behaviour, which lives in the app's rating manager.
        public struct Feedback: Sendable {
            public var isDue: @MainActor () -> Bool
            public var ratePositive: @MainActor () -> Void
            public var rateNegative: @MainActor () -> Void
            public var dismiss: @MainActor () -> Void

            public init(
                isDue: @MainActor @escaping () -> Bool,
                ratePositive: @MainActor @escaping () -> Void,
                rateNegative: @MainActor @escaping () -> Void,
                dismiss: @MainActor @escaping () -> Void
            ) {
                self.isDue = isDue
                self.ratePositive = ratePositive
                self.rateNegative = rateNegative
                self.dismiss = dismiss
            }
        }

        /// The promotional offer banner's behaviour, which lives in the app's offer state.
        public struct PromoOffer: Sendable {
            /// The offer to show, or `nil` when there is none or it was dismissed.
            public var current: @MainActor () -> PromoOfferBannerData?
            public var dismiss: @MainActor () -> Void

            public init(
                current: @MainActor @escaping () -> PromoOfferBannerData?,
                dismiss: @MainActor @escaping () -> Void
            ) {
                self.current = current
                self.dismiss = dismiss
            }
        }

        /// The in-app messages tile's behaviour, which lives in the app's messages manager.
        public struct Messages: Sendable {
            public var current: @MainActor () -> Message?
            /// Runs the current message's action.
            public var open: @MainActor () -> Void
            public var dismiss: @MainActor () -> Void

            public init(
                current: @MainActor @escaping () -> Message?,
                open: @MainActor @escaping () -> Void,
                dismiss: @MainActor @escaping () -> Void
            ) {
                self.current = current
                self.open = open
                self.dismiss = dismiss
            }
        }
    }

    extension Dashboard {
        /// The connection pieces that live in the app target.
        public struct AppConnection: Sendable {
            /// Automation keeps the VPN off on the current network (`TrustedNetworkUtils.isTrustedNetwork`).
            public var isTrustedNetwork: @MainActor () -> Bool
            /// The server the app shows as selected (`Client.preferences.displayedServer`).
            public var displayedServer: @MainActor () -> Server
            /// Selects `server`, which connects or reconnects to it (setting `Client.preferences.displayedServer`).
            public var selectServer: @MainActor (Server) -> Void
            /// Checks, now and then, that the account's information can still be fetched.
            public var verifyAccountInfo: @MainActor () -> Void
            /// Counts a failed connection towards the "connection issues" prompt (`RatingManager`).
            public var handleConnectionError: @MainActor () -> Void
            /// Follows each status update in the app target: the status bar style
            /// (`AppPreferences.lastVPNConnectionStatus`) and, once connected, the "No internet" banner
            /// (`Macros.removeStickyNote()`).
            public var statusChanged: @MainActor (VPNStatus) -> Void
            /// Servers picked in the region list, which the host presents. Called again each time the dashboard
            /// appears: a new stream each time.
            public var serverSelections: @MainActor () -> AsyncStream<Server>

            public init(
                isTrustedNetwork: @MainActor @escaping () -> Bool,
                displayedServer: @MainActor @escaping () -> Server,
                selectServer: @MainActor @escaping (Server) -> Void,
                verifyAccountInfo: @MainActor @escaping () -> Void,
                handleConnectionError: @MainActor @escaping () -> Void,
                statusChanged: @MainActor @escaping (VPNStatus) -> Void,
                serverSelections: @MainActor @escaping () -> AsyncStream<Server>
            ) {
                self.isTrustedNetwork = isTrustedNetwork
                self.displayedServer = displayedServer
                self.selectServer = selectServer
                self.verifyAccountInfo = verifyAccountInfo
                self.handleConnectionError = handleConnectionError
                self.statusChanged = statusChanged
                self.serverSelections = serverSelections
            }
        }

        /// The home screen widget and the Live Activity, which live in the app target.
        public struct Widgets: Sendable {
            /// Saves the widget's connection details (protocol, port, socket) and reloads it. A non-`nil` status
            /// also sets the widget's status and button title.
            public var update: @MainActor (VPNStatus?) -> Void
            /// Saves the widget's connection details, and reloads it only if they changed.
            public var saveConnectionDetails: @MainActor () -> Void
            /// Puts the widget in its logged-out state.
            public var loggedOut: @MainActor () -> Void
            /// Starts or updates the Live Activity with the current connection; nothing when it is turned off.
            public var updateLiveActivity: @MainActor () async -> Void
            public var endLiveActivity: @MainActor () async -> Void

            public init(
                update: @MainActor @escaping (VPNStatus?) -> Void,
                saveConnectionDetails: @MainActor @escaping () -> Void,
                loggedOut: @MainActor @escaping () -> Void,
                updateLiveActivity: @MainActor @escaping () async -> Void,
                endLiveActivity: @MainActor @escaping () async -> Void
            ) {
                self.update = update
                self.saveConnectionDetails = saveConnectionDetails
                self.loggedOut = loggedOut
                self.updateLiveActivity = updateLiveActivity
                self.endLiveActivity = endLiveActivity
            }
        }
    }

    extension Dashboard.ConnectionDependencies {

        @MainActor
        static func live(app: Dashboard.AppConnection, widgets: Dashboard.Widgets) -> Self {
            Self(
                isLoggedIn: { Client.providers.accountProvider.isLoggedIn },
                vpnStatus: { Client.providers.vpnProvider.vpnStatus },
                isTrustedNetwork: app.isTrustedNetwork,
                connectedSince: connectedSince,
                now: { Date() },
                connectionUpdates: {
                    NotificationCenter.default.updates(
                        named: .PIADaemonsDidUpdateVPNStatus,
                        UIApplication.didBecomeActiveNotification
                    )
                },
                ticks: {
                    AsyncStream { continuation in
                        let task = Task {
                            while !Task.isCancelled {
                                continuation.yield()
                                try? await Task.sleep(nanoseconds: 1_000_000_000)
                            }
                            continuation.finish()
                        }
                        continuation.onTermination = { _ in task.cancel() }
                    }
                },
                connect: {
                    app.verifyAccountInfo()
                    let succeeded = await withCheckedContinuation { continuation in
                        // Sendable, so not tied to the main actor: the library may call back on any queue.
                        Client.providers.vpnProvider.connect { @Sendable error in
                            continuation.resume(returning: error == nil)
                        }
                        NotificationCenter.default.post(name: .PIAServerHasBeenUpdated, object: nil)
                    }
                    if !succeeded {
                        log.error("VPN connect failed")
                    }
                    Client.configuration.connectedManually = true
                    do {
                        let preferences = Client.preferences.editable()
                        preferences.lastConnectedRegion = try Client.providers.serverProvider.targetServer
                        preferences.commit()
                    } catch {
                        log.error("Failed to assign lastConnectedRegion: \(error.localizedDescription)")
                    }
                    return succeeded
                },
                disconnect: {
                    // Stops the VPN from reconnecting on its own.
                    Client.configuration.disconnectedManually = true
                    await withCheckedContinuation { continuation in
                        Client.providers.vpnProvider.disconnect { @Sendable _ in continuation.resume() }
                    }
                },
                displayedServer: app.displayedServer,
                showsChangeLocationAlert: { Client.preferences.showReconnectNotifications },
                connectTo: { server in
                    Client.configuration.connectedManually = true
                    app.selectServer(server)
                },
                disableAutomation: {
                    let preferences = Client.preferences.editable()
                    preferences.nmtRulesEnabled = false
                    preferences.commit()
                    NotificationCenter.default.post(name: .PIAQuickSettingsHaveChanged, object: nil)
                },
                reconnect: {
                    Client.providers.vpnProvider.reconnect(after: nil, forceDisconnect: true, nil)
                },
                reinstall: {
                    await withCheckedContinuation { continuation in
                        Client.providers.vpnProvider.install(force: false) { @Sendable _ in continuation.resume() }
                    }
                },
                settingsChanges: {
                    // Settings applies its own changes when it closes; asking again would reconnect twice.
                    NotificationCenter.default.updates(named: .PIAQuickSettingsHaveChanged, .PIASettingsHaveChanged) {
                        $0.userInfo?[NotificationKey.settingsAlreadyApplied] as? Bool != true
                    }
                },
                statusDidChange: { status in
                    app.statusChanged(status)
                    for name in [Notification.Name.PIAServerHasBeenUpdated, .PIAVPNUsageUpdate, .PIADaemonsDidUpdateConnectivity] {
                        NotificationCenter.default.post(name: name, object: nil)
                    }
                },
                refreshUsage: {
                    NotificationCenter.default.post(name: .PIAVPNUsageUpdate, object: nil)
                },
                wait: { seconds in
                    try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                },
                handleConnectionError: app.handleConnectionError,
                updateWidget: widgets.update,
                tunnelStateChanges: {
                    PIATunnelSignal.startObserving()
                    return NotificationCenter.default.updates(named: PIATunnelSignal.sharedStateDidChange.notificationName)
                },
                saveWidgetConnectionDetails: widgets.saveConnectionDetails,
                updateLiveActivity: widgets.updateLiveActivity,
                endLiveActivity: widgets.endLiveActivity,
                widgetLoggedOut: widgets.loggedOut,
                accountEvents: accountEvents,
                refreshAccount: {
                    guard Client.providers.accountProvider.isLoggedIn else { return }
                    Task { @MainActor in
                        try? await Client.providers.accountProvider.refreshAccountInfo()
                    }
                },
                serverSelections: app.serverSelections
            )
        }

        /// When the connection started: the time stored on connecting, else the system's connection date,
        /// else now. The last two are stored, so the timer doesn't restart.
        @MainActor
        private static func connectedSince() -> Date? {
            if let stored = Client.preferences.lastVPNConnectionSuccess {
                return Date(timeIntervalSince1970: stored)
            }
            let date = Client.providers.vpnProvider.connectionDate ?? Date()
            Client.preferences.lastVPNConnectionSuccess = date.timeIntervalSince1970
            return date
        }

        @MainActor
        private static func accountEvents() -> AsyncStream<Dashboard.AccountEvent> {
            AsyncStream { continuation in
                let names: [Notification.Name] = [.PIAAccountDidRefresh, .PIAAccountDidLogout, UIApplication.didBecomeActiveNotification]
                let tasks = names.map { name in
                    Task { @MainActor in
                        for await _ in NotificationCenter.default.notifications(named: name) {
                            switch name {
                            case .PIAAccountDidRefresh: continuation.yield(.refreshed(needsEmail: accountNeedsEmail()))
                            case .PIAAccountDidLogout: continuation.yield(.loggedOut)
                            default: continuation.yield(.becameActive)
                            }
                        }
                    }
                }
                continuation.onTermination = { _ in tasks.forEach { $0.cancel() } }
            }
        }

        @MainActor
        private static func accountNeedsEmail() -> Bool {
            let accountProvider = Client.providers.accountProvider
            guard accountProvider.isLoggedIn, let info = accountProvider.currentUser?.info else { return false }
            return info.email?.isEmpty ?? true
        }
    }

    extension Dashboard.Dependencies {

        /// The dashboard's live dependencies. The host app passes in what only it has: its providers, its
        /// singletons and where each output goes.
        ///
        /// - Parameters:
        ///   - favorites: The app's shared favorites use case.
        ///   - showGeoServers: The app's "Show Geo-located Regions" setting.
        ///   - dedicatedIPs: The address each dedicated IP token had when it was added, by token
        ///     (`AppPreferences.dedicatedTokenIPReleation`).
        ///   - appConnection: The connection pieces that live in the app target.
        ///   - widgets: The home screen widget and the Live Activity.
        ///   - emit: Where the dashboard's outputs go; the host decides what each opens.
        @MainActor
        public static func live(
            tileProvider: TileProvider,
            feedback: Dashboard.Feedback,
            promoOffer: Dashboard.PromoOffer,
            messages: Dashboard.Messages,
            favorites: any FavoriteRegionUseCaseType & Sendable,
            showGeoServers: @MainActor @escaping () -> Bool,
            dedicatedIPs: @MainActor @escaping () -> [String: String],
            appConnection: Dashboard.AppConnection,
            widgets: Dashboard.Widgets,
            emit: @MainActor @escaping (Dashboard.Output) -> Void
        ) -> Self {
            Self(
                orderedTiles: { tileProvider.orderedTiles },
                visibleTiles: { tileProvider.visibleTiles },
                saveOrderedTiles: { tileProvider.orderedTiles = $0 },
                saveVisibleTiles: { tileProvider.visibleTiles = $0 },
                currentFixedTile: {
                    Dashboard.FixedTile(promoOffer: promoOffer.current(), message: messages.current(), isFeedbackDue: feedback.isDue())
                },
                fixedTileUpdates: {
                    NotificationCenter.default.updates(named: .PIAUpdateFixedTiles)
                },
                ratePositive: feedback.ratePositive,
                rateNegative: feedback.rateNegative,
                dismissFeedback: feedback.dismiss,
                dismissPromoOffer: promoOffer.dismiss,
                openMessage: messages.open,
                dismissMessage: {
                    messages.dismiss()
                    // The messages manager posts no update of its own.
                    NotificationCenter.default.post(name: .PIAUpdateFixedTiles, object: nil)
                },
                favoriteServers: { tileEmit in
                    FavoriteServersTile.Dependencies.live(favorites: favorites, showGeoServers: showGeoServers, emit: tileEmit)
                },
                quickConnect: { tileEmit in
                    QuickConnectTile.Dependencies.live(
                        favorites: favorites,
                        showGeoServers: showGeoServers,
                        dedicatedIPs: dedicatedIPs,
                        emit: tileEmit
                    )
                },
                connection: .live(app: appConnection, widgets: widgets),
                emit: emit
            )
        }
    }
#endif
