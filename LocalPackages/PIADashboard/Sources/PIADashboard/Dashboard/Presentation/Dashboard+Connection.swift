//
//  Dashboard+Connection.swift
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

    extension Dashboard {

        /// The VPN connection as the dashboard shows it.
        public struct Connection: Equatable, Sendable {
            public var vpnStatus: VPNStatus
            /// Automation keeps the VPN off on this network. Only read while disconnected.
            public var isTrustedNetwork: Bool
            /// When the current connection started. Only read while connected.
            public var connectedSince: Date?
            /// The time the header's timer was last refreshed.
            public var now: Date

            public init(vpnStatus: VPNStatus = .disconnected, isTrustedNetwork: Bool = false, connectedSince: Date? = nil, now: Date = Date()) {
                self.vpnStatus = vpnStatus
                self.isTrustedNetwork = isTrustedNetwork
                self.connectedSince = connectedSince
                self.now = now
            }

            /// How long the VPN has been connected, or `nil` when it isn't.
            public var elapsed: TimeInterval? {
                guard vpnStatus == .connected, let connectedSince else { return nil }
                return max(0, now.timeIntervalSince(connectedSince))
            }

            /// What the dashboard's header says.
            public var header: Header {
                switch vpnStatus {
                case .connected: .protected(elapsed: elapsed)
                case .connecting: .connecting
                case .disconnecting: .disconnecting
                case .disconnected, .unknown: isTrustedNetwork ? .trustedNetwork : .notProtected
                }
            }

            public var buttonStatus: ConnectionButton.Status {
                switch vpnStatus {
                case .connected: .connected
                case .connecting: .connecting
                case .disconnecting: .disconnecting
                case .disconnected, .unknown: isTrustedNetwork ? .trustedNetwork : .disconnected
                }
            }

            /// The status the widget shows. On a trusted network the widget keeps what it had.
            var widgetStatus: VPNStatus? {
                vpnStatus == .disconnected && isTrustedNetwork ? nil : vpnStatus
            }
        }

        /// The dashboard's header, which the view turns into text and colours.
        public enum Header: Equatable, Sendable {
            /// "Protected", followed by the time connected.
            case protected(elapsed: TimeInterval?)
            case notProtected
            /// Disconnected because Automation trusts the current network.
            case trustedNetwork
            case connecting
            case disconnecting
        }

        /// What the dashboard asks the user before going on.
        public enum Alert: Equatable, Sendable {
            /// Automation keeps the VPN off on this network. Confirming turns Automation off, then connects.
            case automationBlocksConnection(PendingConnection)
            /// Connected and another server was picked. Confirming reconnects to it.
            case changeLocation(Server)
            /// A setting changed while connected. Confirming reconnects to apply it.
            case reconnectToApply
        }

        /// The connection an alert holds until the user confirms it.
        public enum PendingConnection: Equatable, Sendable {
            /// The connect button.
            case connect
            /// A server picked on a tile or in the region list.
            case server(Server)
        }

        /// Account notifications the dashboard follows.
        public enum AccountEvent: Equatable, Sendable {
            /// The account was refreshed; `needsEmail` when the logged-in account has no email.
            case refreshed(needsEmail: Bool)
            case loggedOut
            /// The app came to the foreground.
            case becameActive
        }

        /// The VPN connection and everything that follows it: status, timer, alerts, widget and Live Activity.
        public struct ConnectionDependencies: Sendable {
            /// Status updates are ignored while logged out, so they don't undo the logged-out widget.
            public var isLoggedIn: @MainActor () -> Bool
            public var vpnStatus: @MainActor () -> VPNStatus
            public var isTrustedNetwork: @MainActor () -> Bool
            public var connectedSince: @MainActor () -> Date?
            public var now: @MainActor () -> Date
            /// Fires whenever the connection may have changed.
            public var connectionUpdates: @MainActor () -> AsyncStream<Void>
            /// Fires every second, for the header's timer.
            public var ticks: @MainActor () -> AsyncStream<Void>
            /// Starts a connection by hand; `true` when the VPN accepted the request.
            public var connect: @MainActor () async -> Bool
            /// Disconnects by hand, so the VPN doesn't reconnect on its own.
            public var disconnect: @MainActor () async -> Void
            /// The server the dashboard shows as selected.
            public var displayedServer: @MainActor () -> Server
            /// The user's "Show reconnect notifications" setting: ask before changing location while connected.
            public var showsChangeLocationAlert: @MainActor () -> Bool
            /// Makes `server` the selected one, which connects or reconnects to it.
            public var connectTo: @MainActor (Server) -> Void
            public var disableAutomation: @MainActor () -> Void
            public var reconnect: @MainActor () async -> Void
            /// Saves the VPN profile again, so a changed setting applies on the next connection.
            public var reinstall: @MainActor () async -> Void
            /// Fires when a setting that needs a reconnection changed.
            public var settingsChanges: @MainActor () -> AsyncStream<Void>
            /// Tells the tiles that follow the connection (region, usage, IP) and the app to refresh.
            public var statusDidChange: @MainActor (VPNStatus) -> Void
            public var refreshUsage: @MainActor () -> Void
            public var wait: @MainActor (TimeInterval) async -> Void
            /// Counts a failed connection towards the "connection issues" feedback prompt.
            public var handleConnectionError: @MainActor () -> Void
            /// Saves the widget's connection details and reloads it; a non-`nil` status also sets its status and button.
            public var updateWidget: @MainActor (VPNStatus?) -> Void
            /// Fires when the tunnel reports the connection it resolved (protocol, port, socket).
            public var tunnelStateChanges: @MainActor () -> AsyncStream<Void>
            /// Saves the widget's connection details, and reloads it if they changed.
            public var saveWidgetConnectionDetails: @MainActor () -> Void
            public var updateLiveActivity: @MainActor () async -> Void
            public var endLiveActivity: @MainActor () async -> Void
            /// Puts the widget in its logged-out state.
            public var widgetLoggedOut: @MainActor () -> Void
            public var accountEvents: @MainActor () -> AsyncStream<AccountEvent>
            public var refreshAccount: @MainActor () async -> Void
            /// Servers picked outside the dashboard's tiles, such as in the region list, which connect the way a
            /// tile's do.
            public var serverSelections: @MainActor () -> AsyncStream<Server>

            public init(
                isLoggedIn: @MainActor @escaping () -> Bool,
                vpnStatus: @MainActor @escaping () -> VPNStatus,
                isTrustedNetwork: @MainActor @escaping () -> Bool,
                connectedSince: @MainActor @escaping () -> Date?,
                now: @MainActor @escaping () -> Date,
                connectionUpdates: @MainActor @escaping () -> AsyncStream<Void>,
                ticks: @MainActor @escaping () -> AsyncStream<Void>,
                connect: @MainActor @escaping () async -> Bool,
                disconnect: @MainActor @escaping () async -> Void,
                displayedServer: @MainActor @escaping () -> Server,
                showsChangeLocationAlert: @MainActor @escaping () -> Bool,
                connectTo: @MainActor @escaping (Server) -> Void,
                disableAutomation: @MainActor @escaping () -> Void,
                reconnect: @MainActor @escaping () async -> Void,
                reinstall: @MainActor @escaping () async -> Void,
                settingsChanges: @MainActor @escaping () -> AsyncStream<Void>,
                statusDidChange: @MainActor @escaping (VPNStatus) -> Void,
                refreshUsage: @MainActor @escaping () -> Void,
                wait: @MainActor @escaping (TimeInterval) async -> Void,
                handleConnectionError: @MainActor @escaping () -> Void,
                updateWidget: @MainActor @escaping (VPNStatus?) -> Void,
                tunnelStateChanges: @MainActor @escaping () -> AsyncStream<Void>,
                saveWidgetConnectionDetails: @MainActor @escaping () -> Void,
                updateLiveActivity: @MainActor @escaping () async -> Void,
                endLiveActivity: @MainActor @escaping () async -> Void,
                widgetLoggedOut: @MainActor @escaping () -> Void,
                accountEvents: @MainActor @escaping () -> AsyncStream<AccountEvent>,
                refreshAccount: @MainActor @escaping () async -> Void,
                serverSelections: @MainActor @escaping () -> AsyncStream<Server>
            ) {
                self.isLoggedIn = isLoggedIn
                self.vpnStatus = vpnStatus
                self.isTrustedNetwork = isTrustedNetwork
                self.connectedSince = connectedSince
                self.now = now
                self.connectionUpdates = connectionUpdates
                self.ticks = ticks
                self.connect = connect
                self.disconnect = disconnect
                self.displayedServer = displayedServer
                self.showsChangeLocationAlert = showsChangeLocationAlert
                self.connectTo = connectTo
                self.disableAutomation = disableAutomation
                self.reconnect = reconnect
                self.reinstall = reinstall
                self.settingsChanges = settingsChanges
                self.statusDidChange = statusDidChange
                self.refreshUsage = refreshUsage
                self.wait = wait
                self.handleConnectionError = handleConnectionError
                self.updateWidget = updateWidget
                self.tunnelStateChanges = tunnelStateChanges
                self.saveWidgetConnectionDetails = saveWidgetConnectionDetails
                self.updateLiveActivity = updateLiveActivity
                self.endLiveActivity = endLiveActivity
                self.widgetLoggedOut = widgetLoggedOut
                self.accountEvents = accountEvents
                self.refreshAccount = refreshAccount
                self.serverSelections = serverSelections
            }

            /// The connection as it stands. The trusted network and start time are read only when they matter:
            /// reading the trusted network also updates the widget, and reading the start time may store it.
            @MainActor
            func currentConnection() -> Connection {
                let status = vpnStatus()
                return Connection(
                    vpnStatus: status,
                    isTrustedNetwork: status == .disconnected && isTrustedNetwork(),
                    connectedSince: status == .connected ? connectedSince() : nil,
                    now: now()
                )
            }
        }
    }
#endif
