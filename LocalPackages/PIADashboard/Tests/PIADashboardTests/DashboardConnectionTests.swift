//
//  DashboardConnectionTests.swift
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
    import CoreArchitecture
    import Foundation
    import PIALibrary
    import Testing

    @testable import PIADashboard

    @MainActor
    struct DashboardConnectionTests {

        private let spy = DashboardDependencySpy()
        private let start = Date(timeIntervalSince1970: 1_000)

        private func makeStore(
            connection: Dashboard.Connection = Dashboard.Connection(),
            alert: Dashboard.Alert? = nil
        ) -> TestStore<Dashboard.State, Dashboard.Action> {
            TestStore(
                initial: Dashboard.State(orderedTiles: [.region], visibleTiles: [.region], connection: connection, alert: alert),
                reduce: Dashboard.Reducer(dependencies: spy.makeDependencies()).reduce
            )
        }

        private func connection(_ status: VPNStatus, trusted: Bool = false, since: Date? = nil) -> Dashboard.Connection {
            Dashboard.Connection(vpnStatus: status, isTrustedNetwork: trusted, connectedSince: since, now: start)
        }

        /// Receives actions until a connection change, skipping the fixed tile's.
        private func receiveConnectionChange(_ sut: TestStore<Dashboard.State, Dashboard.Action>) async throws -> Dashboard.Connection {
            while true {
                let action = try #require(await sut.receive())
                if case .connectionChanged(let connection) = action {
                    return connection
                }
            }
        }

        // MARK: Status

        @Test(
            "The header and the button follow the status",
            arguments: [
                (VPNStatus.connected, false, Dashboard.Header.protected(elapsed: 0), ConnectionButton.Status.connected),
                (.connecting, false, .connecting, .connecting),
                (.disconnecting, false, .disconnecting, .disconnecting),
                (.disconnected, false, .notProtected, .disconnected),
                (.disconnected, true, .trustedNetwork, .trustedNetwork)
            ]
        )
        func headerAndButton(status: VPNStatus, trusted: Bool, header: Dashboard.Header, button: ConnectionButton.Status) {
            let connection = Dashboard.Connection(vpnStatus: status, isTrustedNetwork: trusted, connectedSince: start, now: start)

            #expect(connection.header == header)
            #expect(connection.buttonStatus == button)
        }

        @Test("Connected, the header counts the time since the connection started")
        func elapsed() {
            let connection = Dashboard.Connection(vpnStatus: .connected, connectedSince: start, now: start.addingTimeInterval(3_723))

            #expect(connection.header == .protected(elapsed: 3_723))
        }

        @Test("Appearing reads the connection, then follows its updates")
        func appearing() async throws {
            let sut = makeStore()
            spy.vpnStatus = .connecting

            sut.send(.onAppear)
            #expect(try await receiveConnectionChange(sut) == connection(.connecting))

            spy.vpnStatus = .connected
            spy.connectedSince = start
            spy.connectionUpdates.yield()
            #expect(try await receiveConnectionChange(sut) == connection(.connected, since: start))
            #expect(sut.state.header == .protected(elapsed: 0))
            await sut.finish()
        }

        @Test("The trusted network is only read while disconnected, and the start time only while connected")
        func readsOnlyWhatMatters() {
            spy.isTrustedNetwork = true
            spy.connectedSince = start
            let dependencies = spy.makeConnectionDependencies()

            spy.vpnStatus = .connected
            #expect(dependencies.currentConnection() == connection(.connected, since: start))

            spy.vpnStatus = .disconnected
            #expect(dependencies.currentConnection() == connection(.disconnected, trusted: true))
        }

        @Test("An unknown status keeps the last known one")
        func unknownStatus() async {
            let sut = makeStore(connection: connection(.connected, since: start))

            sut.send(.connectionChanged(connection(.unknown)))
            await sut.finish()

            #expect(sut.state.connection == connection(.connected, since: start))
            #expect(spy.connectionCalls.isEmpty)
        }

        // MARK: Widget, Live Activity and tiles

        @Test("Every update refreshes the tiles, the widget and the Live Activity")
        func reportsEveryUpdate() async {
            let sut = makeStore()

            sut.send(.connectionChanged(connection(.disconnected)))
            await sut.finish()
            #expect(spy.connectionCalls == [.statusDidChange(.disconnected), .updateWidget(.disconnected), .updateLiveActivity])

            sut.send(.connectionChanged(connection(.disconnected)))
            sut.send(.connectionChanged(connection(.connecting)))
            await sut.finish()
            #expect(spy.count(of: .updateWidget(.disconnected)) == 2)
            #expect(spy.count(of: .updateWidget(.connecting)) == 1)
            #expect(spy.count(of: .updateLiveActivity) == 3)
        }

        @Test("Status updates are ignored while logged out")
        func loggedOutUpdates() async throws {
            let sut = makeStore()
            spy.isLoggedIn = false

            sut.send(.onAppear)
            spy.connectionUpdates.yield()
            while let action = await sut.receive(timeout: 0.2) {
                if case .connectionChanged = action {
                    Issue.record("Unexpected \(action)")
                }
            }
            await sut.finish()

            #expect(spy.connectionCalls.isEmpty)
        }

        @Test("On a trusted network the widget keeps its status")
        func trustedNetworkWidget() async {
            let sut = makeStore()

            sut.send(.connectionChanged(connection(.disconnected, trusted: true)))
            await sut.finish()

            #expect(spy.connectionCalls.contains(.updateWidget(nil)))
        }

        @Test("The tunnel's connection details go to the widget")
        func tunnelStateChanges() async throws {
            let sut = makeStore()

            sut.send(.onAppear)
            _ = try await receiveConnectionChange(sut)
            spy.tunnelStateChanges.yield()
            spy.tunnelStateChanges.finish()
            await sut.finish()

            #expect(spy.count(of: .saveWidgetConnectionDetails) == 1)
        }

        // MARK: Timer

        @Test("The timer runs while connected and stops on leaving")
        func timer() async throws {
            let sut = makeStore()
            spy.vpnStatus = .connected

            sut.send(.connectionChanged(connection(.connected, since: start)))
            spy.connectedSince = start
            spy.now = start.addingTimeInterval(5)
            spy.ticks.yield()
            #expect(try #require(await sut.receive()) == .timerTicked(now: start.addingTimeInterval(5), connectedSince: start))
            #expect(sut.state.header == .protected(elapsed: 5))

            spy.vpnStatus = .disconnecting
            sut.send(.connectionChanged(connection(.disconnecting)))
            spy.ticks.yield()
            #expect(await sut.receive(timeout: 0.1) == nil)
            #expect(sut.state.header == .disconnecting)
            await sut.finish()
        }

        @Test("A new start time restarts the count, as after picking another server")
        func timerFollowsStartTime() async throws {
            let sut = makeStore()
            let restart = start.addingTimeInterval(60)
            spy.vpnStatus = .connected

            sut.send(.connectionChanged(connection(.connected, since: start)))
            spy.connectedSince = restart
            spy.now = restart.addingTimeInterval(2)
            spy.ticks.yield()
            _ = await sut.receive()

            #expect(sut.state.header == .protected(elapsed: 2))
            await sut.finish()
        }

        @Test("A tick after the VPN disconnected, before the update arrives, is skipped")
        func tickAfterDisconnect() async {
            let sut = makeStore()
            spy.vpnStatus = .disconnected

            sut.send(.connectionChanged(connection(.connected, since: start)))
            spy.ticks.yield()

            #expect(await sut.receive(timeout: 0.1) == nil)
            await sut.finish()
        }

        // MARK: Connect button

        @Test("Tapping while disconnected connects, then refreshes usage and the account")
        func tapConnects() async throws {
            let sut = makeStore()
            spy.statusAfterConnect = .connecting

            sut.send(.connectButtonTapped)
            #expect(try #require(await sut.receive()) == .connectFinished(succeeded: true, isBlockedByTrustedNetwork: false))
            await sut.finish()

            #expect(spy.count(of: .connect) == 1)
            #expect(spy.count(of: .refreshUsage) == 2)
            #expect(spy.connectionCalls.contains(.wait(Dashboard.Reducer.UsageRefreshDelay.afterConnect)))
            #expect(spy.count(of: .refreshAccount) == 1)
            #expect(sut.state.alert == nil)
        }

        @Test("The usage refresh after connecting doesn't wait for a slow account refresh", .timeLimit(.minutes(1)))
        func usageRefreshDoesNotWaitForAccount() async throws {
            let sut = makeStore()
            spy.statusAfterConnect = .connecting
            spy.withholdsAccountRefresh = true

            sut.send(.connectButtonTapped)
            #expect(try #require(await sut.receive()) == .connectFinished(succeeded: true, isBlockedByTrustedNetwork: false))

            // Hangs, and hits the time limit, if the delayed usage refresh waits for the account.
            let delay = DashboardDependencySpy.ConnectionCall.wait(Dashboard.Reducer.UsageRefreshDelay.afterConnect)
            for await _ in spy.usageRefreshes {
                let calls = spy.connectionCalls
                if let waited = calls.firstIndex(of: delay), let refreshed = calls.lastIndex(of: .refreshUsage), refreshed > waited {
                    break
                }
            }

            spy.withholdsAccountRefresh = false
            spy.answerPendingAccountRefreshes()
            await sut.finish()
            #expect(spy.count(of: .refreshAccount) == 1)
        }

        @Test("Tapping in any other status disconnects", arguments: [VPNStatus.connecting, .connected, .disconnecting])
        func tapDisconnects(status: VPNStatus) async throws {
            let sut = makeStore(connection: connection(status, since: start))
            spy.vpnStatus = status

            sut.send(.connectButtonTapped)
            #expect(try #require(await sut.receive()) == .disconnectFinished)
            #expect(try #require(await sut.receive()) == .connectionChanged(connection(.disconnected)))
            await sut.finish()

            #expect(spy.count(of: .disconnect) == 1)
            #expect(spy.count(of: .connect) == 0)
            #expect(spy.count(of: .refreshUsage) == 2)
            #expect(spy.connectionCalls.contains(.wait(Dashboard.Reducer.UsageRefreshDelay.afterDisconnect)))
            #expect(spy.count(of: .refreshAccount) == 1)
        }

        @Test("A second tap before the status update arrives disconnects rather than connecting twice")
        func doubleTap() async {
            let sut = makeStore()
            spy.statusAfterConnect = .connecting

            sut.send(.connectButtonTapped)
            sut.send(.connectButtonTapped)
            await sut.finish()

            #expect(spy.count(of: .connect) == 1)
            #expect(spy.count(of: .disconnect) == 1)
        }

        @Test("A failed connection counts towards the connection issues prompt")
        func connectFails() async throws {
            let sut = makeStore()
            spy.connectSucceeds = false

            sut.send(.connectButtonTapped)
            _ = await sut.receive()
            await sut.finish()

            #expect(spy.count(of: .handleConnectionError) == 1)
        }

        @Test("Automation keeping the VPN off asks to turn it off, then connects again")
        func connectBlockedByAutomation() async throws {
            let sut = makeStore()
            spy.isTrustedNetwork = true

            sut.send(.connectButtonTapped)
            #expect(try #require(await sut.receive()) == .connectFinished(succeeded: true, isBlockedByTrustedNetwork: true))
            #expect(sut.state.alert == .automationBlocksConnection(.connect))
            #expect(sut.state.connectionButtonStatus == .trustedNetwork)

            spy.isTrustedNetwork = false
            sut.send(.alertConfirmed(.automationBlocksConnection(.connect)))
            #expect(sut.state.alert == nil)
            #expect(try #require(await sut.receive()) == .connectFinished(succeeded: true, isBlockedByTrustedNetwork: false))
            await sut.finish()

            let automationAndConnects = spy.connectionCalls.filter { $0 == .connect || $0 == .disableAutomation }
            #expect(automationAndConnects == [.connect, .disableAutomation, .connect])
        }

        @Test("Automation keeping the VPN off doesn't replace an alert on screen")
        func connectBlockedKeepsAlert() async {
            let server = makeServer("Japan")
            let sut = makeStore(alert: .changeLocation(server))

            sut.send(.connectFinished(succeeded: true, isBlockedByTrustedNetwork: true))
            await sut.finish()

            #expect(sut.state.alert == .changeLocation(server))
            #expect(sut.state.connectionButtonStatus == .trustedNetwork)
        }

        // MARK: Server selection

        @Test("Disconnected, a picked server connects right away")
        func serverWhileDisconnected() async {
            let sut = makeStore()
            let server = makeServer("Germany")

            sut.send(.serverSelected(server))
            await sut.finish()

            #expect(spy.connectionCalls == [.connectTo(server)])
        }

        @Test("On a trusted network, a picked server asks to turn Automation off first")
        func serverOnTrustedNetwork() async throws {
            let sut = makeStore()
            let server = makeServer("Germany")
            spy.isTrustedNetwork = true

            sut.send(.serverSelected(server))
            #expect(try #require(await sut.receive()) == .alertPresented(.automationBlocksConnection(.server(server))))
            #expect(spy.connectionCalls.isEmpty)

            sut.send(.alertConfirmed(.automationBlocksConnection(.server(server))))
            await sut.finish()

            #expect(spy.connectionCalls == [.disableAutomation, .connectTo(server)])
        }

        @Test("A server picked in the region list goes through the same prompts as a tile's")
        func regionListSelection() async throws {
            let sut = makeStore()
            let server = makeServer("Germany")
            spy.vpnStatus = .connected
            spy.connectedSince = start
            spy.showsChangeLocationAlert = true

            sut.send(.onAppear)
            _ = try await receiveConnectionChange(sut)
            spy.serverSelections.yield(server)
            spy.serverSelections.finish()

            var received: [Dashboard.Action] = []
            while received.last != .alertPresented(.changeLocation(server)) {
                received.append(try #require(await sut.receive()))
            }
            #expect(received.contains(.serverSelected(server)))
            #expect(!spy.connectionCalls.contains(.connectTo(server)))
            await sut.finish()
        }

        @Test("Connected, the server already selected is left alone")
        func sameServer() async {
            let sut = makeStore(connection: connection(.connected, since: start))
            spy.vpnStatus = .connected
            spy.displayedServer = makeServer("Germany")

            sut.send(.serverSelected(makeServer("Germany")))
            await sut.finish()

            #expect(sut.unconsumedActionCount == 0)
            #expect(spy.connectionCalls.isEmpty)
        }

        @Test("Connected, the same region with a dedicated IP is another server")
        func dedicatedIPServer() async throws {
            let sut = makeStore(connection: connection(.connected, since: start))
            let server = makeServer("Germany", dipToken: "token")
            spy.vpnStatus = .connected
            spy.displayedServer = makeServer("Germany")

            sut.send(.serverSelected(server))
            await sut.finish()

            #expect(spy.connectionCalls == [.connectTo(server)])
        }

        @Test("Connected, another server asks before changing location when the user wants to be asked")
        func changeLocationAlert() async throws {
            let sut = makeStore(connection: connection(.connected, since: start))
            let server = makeServer("Japan")
            spy.vpnStatus = .connected
            spy.showsChangeLocationAlert = true

            sut.send(.serverSelected(server))
            #expect(try #require(await sut.receive()) == .alertPresented(.changeLocation(server)))
            #expect(sut.state.alert == .changeLocation(server))

            sut.send(.alertConfirmed(.changeLocation(server)))
            await sut.finish()

            #expect(spy.connectionCalls == [.connectTo(server)])
        }

        @Test("Cancelling an alert does nothing")
        func alertDismissed() async {
            let sut = makeStore(alert: .changeLocation(makeServer("Japan")))

            sut.send(.alertDismissed)
            await sut.finish()

            #expect(sut.state.alert == nil)
            #expect(spy.connectionCalls.isEmpty)
        }

        // MARK: Settings

        @Test("A setting changed while connected asks to reconnect")
        func settingsChangedWhileConnected() async throws {
            let sut = makeStore(connection: connection(.connected, since: start))

            sut.send(.settingsChanged)
            #expect(sut.state.alert == .reconnectToApply)

            sut.send(.alertConfirmed(.reconnectToApply))
            await sut.finish()

            #expect(spy.connectionCalls == [.reconnect])
        }

        @Test("A setting changed while disconnected saves the profile again, then reads the connection")
        func settingsChangedWhileDisconnected() async throws {
            let sut = makeStore(connection: connection(.disconnected, trusted: true))

            sut.send(.settingsChanged)
            #expect(try #require(await sut.receive()) == .connectionChanged(connection(.disconnected)))
            await sut.finish()

            #expect(sut.state.alert == nil)
            #expect(sut.state.connectionButtonStatus == .disconnected)
            #expect(spy.connectionCalls.first == .reinstall)
        }

        @Test("A setting change doesn't replace an alert on screen")
        func settingsChangedKeepsAlert() async {
            let server = makeServer("Japan")
            let sut = makeStore(connection: connection(.connected, since: start), alert: .changeLocation(server))

            sut.send(.settingsChanged)
            await sut.finish()

            #expect(sut.state.alert == .changeLocation(server))
        }

        @Test("Setting changes arrive from their stream")
        func settingsChangesStream() async throws {
            let sut = makeStore()

            sut.send(.onAppear)
            _ = try await receiveConnectionChange(sut)
            spy.settingsChanges.yield()
            var received: Dashboard.Action?
            repeat {
                received = await sut.receive()
            } while received != nil && received != .settingsChanged
            #expect(received == .settingsChanged)
            await sut.finish()
        }

        // MARK: Account

        @Test("An account with no email asks the host for one")
        func accountNeedsEmail() async {
            let sut = makeStore()

            sut.send(.account(.refreshed(needsEmail: true)))
            sut.send(.account(.refreshed(needsEmail: false)))
            await sut.finish()

            #expect(spy.emittedOutputs == [.showAddEmail])
        }

        @Test("Logging out resets the widget, ends the Live Activity and goes back to login; the next connection is reported again")
        func loggedOut() async {
            let sut = makeStore()
            sut.send(.connectionChanged(connection(.disconnected)))
            await sut.finish()

            sut.send(.account(.loggedOut))
            await sut.finish()
            #expect(spy.connectionCalls.suffix(2) == [.widgetLoggedOut, .endLiveActivity])
            #expect(spy.emittedOutputs == [.showLogin])

            sut.send(.connectionChanged(connection(.disconnected)))
            await sut.finish()
            #expect(spy.count(of: .updateWidget(.disconnected)) == 2)
        }

        @Test("Coming to the foreground refreshes the account")
        func becameActive() async {
            let sut = makeStore()

            sut.send(.account(.becameActive))
            await sut.finish()

            #expect(spy.connectionCalls == [.refreshAccount])
        }
    }
#endif
