//
//  Dashboard+ConnectionReducer.swift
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
    import CoreArchitecture
    import Foundation
    import PIALibrary

    extension Dashboard.Reducer {

        /// Seconds before the usage tile is refreshed, giving the tunnel time to report its traffic.
        enum UsageRefreshDelay {
            static let afterConnect: TimeInterval = 5
            static let afterDisconnect: TimeInterval = 1
        }

        private var connection: Dashboard.ConnectionDependencies { dependencies.connection }

        /// The connection, settings, tunnel and account observers, started on appear. Re-appearing restarts
        /// each under its own id rather than adding a second one.
        var observeConnection: Effect<Dashboard.Action> {
            .merge(
                .stream(id: Dashboard.EffectID.connectionUpdates) { [connection] send in
                    // Status updates are ignored while logged out.
                    if connection.isLoggedIn() {
                        send(.connectionChanged(connection.currentConnection()))
                    }
                    for await _ in connection.connectionUpdates() where connection.isLoggedIn() {
                        send(.connectionChanged(connection.currentConnection()))
                    }
                },
                .stream(id: Dashboard.EffectID.settingsChanges) { [connection] send in
                    for await _ in connection.settingsChanges() {
                        send(.settingsChanged)
                    }
                },
                .stream(id: Dashboard.EffectID.tunnelStateChanges) { [connection] _ in
                    for await _ in connection.tunnelStateChanges() {
                        connection.saveWidgetConnectionDetails()
                    }
                },
                .stream(id: Dashboard.EffectID.accountEvents) { [connection] send in
                    for await event in connection.accountEvents() {
                        send(.account(event))
                    }
                },
                .stream(id: Dashboard.EffectID.serverSelections) { [connection] send in
                    for await server in connection.serverSelections() {
                        send(.serverSelected(server))
                    }
                }
            )
        }

        func reduceConnection(_ state: inout Dashboard.State, _ action: Dashboard.Action) -> Effect<Dashboard.Action>? {
            switch action {
            case .connectionChanged(let current):
                return connectionChanged(&state, to: current)

            case .timerTicked(let now, let connectedSince):
                guard state.connection.vpnStatus == .connected else { return nil }
                state.connection.now = now
                state.connection.connectedSince = connectedSince
                return nil

            case .connectButtonTapped:
                // Decided on the VPN's own status rather than the last one shown, so a second tap before the
                // status update arrives disconnects instead of connecting twice.
                return .merge(
                    .fireAndForget { [connection] in connection.refreshUsage() },
                    .task { [connection] in
                        switch connection.vpnStatus() {
                        case .disconnected, .unknown:
                            return await Self.connect(connection)
                        case .connecting, .connected, .disconnecting:
                            // Disconnecting also cancels a connection attempt.
                            await connection.disconnect()
                            return .disconnectFinished
                        }
                    }
                )

            case .connectFinished(let succeeded, let isBlockedByTrustedNetwork):
                var effects: [Effect<Dashboard.Action>] = [refreshUsage(after: UsageRefreshDelay.afterConnect)]
                if !succeeded {
                    effects.append(.fireAndForget { [connection] in connection.handleConnectionError() })
                }
                if isBlockedByTrustedNetwork {
                    state.connection.isTrustedNetwork = true
                    // Another alert on screen wins, as for a changed setting.
                    if state.alert == nil {
                        state.alert = .automationBlocksConnection(.connect)
                    }
                }
                return .merge(effects)

            case .disconnectFinished:
                return .merge(
                    .task { [connection] in .connectionChanged(connection.currentConnection()) },
                    refreshUsage(after: UsageRefreshDelay.afterDisconnect)
                )

            case .serverSelected(let server):
                return serverSelected(server)

            case .alertPresented(let alert):
                state.alert = alert
                return nil

            case .alertConfirmed(let alert):
                state.alert = nil
                switch alert {
                case .automationBlocksConnection(.connect):
                    return .task { [connection] in
                        connection.disableAutomation()
                        return await Self.connect(connection)
                    }
                case .automationBlocksConnection(.server(let server)):
                    return .fireAndForget { [connection] in
                        connection.disableAutomation()
                        connection.connectTo(server)
                    }
                case .changeLocation(let server):
                    return .task { [connection] in Self.connect(connection, to: server) }
                case .reconnectToApply:
                    return .fireAndForget { [connection] in
                        await connection.reconnect()
                    }
                }

            case .alertDismissed:
                state.alert = nil
                return nil

            case .settingsChanged:
                guard state.connection.vpnStatus == .disconnected else {
                    // Another alert on screen wins; the setting applies on the next connection anyway.
                    if state.alert == nil {
                        state.alert = .reconnectToApply
                    }
                    return nil
                }
                // The change may have been Automation, which changes whether this network keeps the VPN off.
                return .task { [connection] in
                    await connection.reinstall()
                    return .connectionChanged(connection.currentConnection())
                }

            case .account(.refreshed(let needsEmail)):
                guard needsEmail else { return nil }
                return .fireAndForget { [dependencies] in dependencies.emit(.showAddEmail) }

            case .account(.loggedOut):
                // Logging in again reports the connection afresh.
                state.reportedStatus = nil
                return .merge(
                    .cancel(id: Dashboard.EffectID.connectionTimer),
                    .fireAndForget { [dependencies, connection] in
                        connection.widgetLoggedOut()
                        dependencies.emit(.showLogin)
                        await connection.endLiveActivity()
                    }
                )

            case .account(.becameActive):
                return .fireAndForget { [connection] in
                    await connection.refreshAccount()
                }

            default:
                return nil
            }
        }

        /// Keeps the last known state through `.unknown`. Every update refreshes the
        /// tiles, the widget and the Live Activity, so coming back to the app restores a Live Activity the
        /// system ended; the Live Activity manager skips updates that change nothing.
        private func connectionChanged(_ state: inout Dashboard.State, to current: Dashboard.Connection) -> Effect<Dashboard.Action>? {
            guard current.vpnStatus != .unknown else { return nil }
            state.connection = current
            let previous = state.reportedStatus
            state.reportedStatus = current.vpnStatus

            let widgetStatus = current.widgetStatus
            let report: Effect<Dashboard.Action> = .fireAndForget { [connection] in
                connection.statusDidChange(current.vpnStatus)
                connection.updateWidget(widgetStatus)
                await connection.updateLiveActivity()
            }
            switch (previous, current.vpnStatus) {
            case (.connected, .connected):
                return report
            case (_, .connected):
                return .merge(report, timer)
            default:
                return .merge(report, .cancel(id: Dashboard.EffectID.connectionTimer))
            }
        }

        private var timer: Effect<Dashboard.Action> {
            .stream(id: Dashboard.EffectID.connectionTimer) { [connection] send in
                // A tick between the VPN disconnecting and the status update arriving is skipped: reading the
                // start time then would store a stale one for the next connection.
                for await _ in connection.ticks() where connection.vpnStatus() == .connected {
                    send(.timerTicked(now: connection.now(), connectedSince: connection.connectedSince()))
                }
            }
        }

        /// Disconnected, a picked server connects right away. Connected, the server already selected is left
        /// alone, and another one asks first when the user wants to be asked.
        func serverSelected(_ server: Server) -> Effect<Dashboard.Action> {
            .task { [connection] in
                if connection.vpnStatus() == .connected {
                    let current = connection.displayedServer()
                    guard server.identifier != current.identifier || server.dipToken != current.dipToken else { return nil }
                    if connection.showsChangeLocationAlert() {
                        return .alertPresented(.changeLocation(server))
                    }
                }
                return Self.connect(connection, to: server)
            }
        }

        /// Selects `server`, asking first if Automation keeps the VPN off on this network.
        @MainActor
        private static func connect(_ connection: Dashboard.ConnectionDependencies, to server: Server) -> Dashboard.Action? {
            if connection.isTrustedNetwork() {
                return .alertPresented(.automationBlocksConnection(.server(server)))
            }
            connection.connectTo(server)
            return nil
        }

        @MainActor
        private static func connect(_ connection: Dashboard.ConnectionDependencies) async -> Dashboard.Action {
            let succeeded = await connection.connect()
            let isBlocked = connection.vpnStatus() == .disconnected && connection.isTrustedNetwork()
            return .connectFinished(succeeded: succeeded, isBlockedByTrustedNetwork: isBlocked)
        }

        /// Also refreshes the account right away, so the subscription and email checks follow a connection change.
        private func refreshUsage(after delay: TimeInterval) -> Effect<Dashboard.Action> {
            .fireAndForget { [connection] in
                // The usage refresh keeps its own delay, without waiting for the account request.
                async let account: Void = connection.refreshAccount()
                await connection.wait(delay)
                connection.refreshUsage()
                await account
            }
        }
    }
#endif
