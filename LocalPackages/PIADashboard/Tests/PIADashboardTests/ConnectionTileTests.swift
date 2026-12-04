//
//  ConnectionTileTests.swift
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
    import PIALocalizations
    import Testing

    @testable import PIADashboard

    private let defaultOpenVPN = ConnectionTile.OpenVPNSettings(cipher: "AES-128-GCM", auth: "SHA256")
    private let automatic = L10n.Global.automatic

    struct ConnectionTileDetailsTests {

        @Test("WireGuard shows its fixed port, transport and crypto")
        func wireGuard() {
            let details = ConnectionTile.Details(ConnectionTile.Settings(vpnProtocol: .wireGuard, openVPN: defaultOpenVPN))

            #expect(
                details
                    == ConnectionTile.Details(
                        vpnProtocol: "WireGuard®",
                        port: "1337",
                        authentication: "Poly1305",
                        encryption: "ChaCha20",
                        transport: "UDP",
                        handshake: "Noise_IK"
                    )
            )
        }

        @Test("OpenVPN shows the selected transport, port and crypto")
        func openVPN() {
            let openVPN = ConnectionTile.OpenVPNSettings(transport: "TCP", port: 443, cipher: "AES-256-GCM", auth: "SHA256")
            let details = ConnectionTile.Details(ConnectionTile.Settings(vpnProtocol: .openVPN, openVPN: openVPN))

            #expect(
                details
                    == ConnectionTile.Details(
                        vpnProtocol: "OpenVPN",
                        port: "443",
                        authentication: "SHA256",
                        encryption: "AES-256-GCM",
                        transport: "TCP",
                        handshake: "RSA-4096"
                    )
            )
        }

        @Test(
            "OpenVPN without a transport, or without a port, leaves the port to the tunnel",
            arguments: [
                ConnectionTile.OpenVPNSettings(transport: nil, port: 443, cipher: "AES-128-GCM", auth: "SHA256"),
                ConnectionTile.OpenVPNSettings(transport: "UDP", port: 0, cipher: "AES-128-GCM", auth: "SHA256")
            ])
        func openVPNAutomaticPort(openVPN: ConnectionTile.OpenVPNSettings) {
            let details = ConnectionTile.Details(ConnectionTile.Settings(vpnProtocol: .openVPN, openVPN: openVPN))

            #expect(details.port == automatic)
            #expect(details.transport == (openVPN.transport ?? automatic))
        }

        @Test(
            "Automatic, or a protocol the app no longer runs, shows no details until connected",
            arguments: [
                ConnectionTile.VPNProtocol.automatic, nil
            ])
        func unresolved(vpnProtocol: ConnectionTile.VPNProtocol?) {
            let details = ConnectionTile.Details(ConnectionTile.Settings(vpnProtocol: vpnProtocol, openVPN: defaultOpenVPN))

            #expect(details.vpnProtocol == (vpnProtocol == nil ? "---" : automatic))
            #expect([details.port, details.authentication, details.encryption, details.transport, details.handshake].allSatisfy { $0 == "---" })
        }

        @Test("Connected under Automatic, it names the protocol and shows what the tunnel resolved")
        func automaticResolved() {
            let settings = ConnectionTile.Settings(
                vpnProtocol: .automatic,
                openVPN: defaultOpenVPN,
                resolved: ConnectionTile.ResolvedConnection(vpnProtocol: .openVPN, transport: "TCP", port: 8443)
            )

            #expect(
                ConnectionTile.Details(settings)
                    == ConnectionTile.Details(
                        vpnProtocol: "\(automatic) (OpenVPN)",
                        port: "8443",
                        authentication: "SHA256",
                        encryption: "AES-128-GCM",
                        transport: "TCP",
                        handshake: "RSA-4096"
                    )
            )
        }

        @Test("Connected over OpenVPN on an automatic transport, it shows the transport and port the tunnel picked")
        func openVPNResolved() {
            let settings = ConnectionTile.Settings(
                vpnProtocol: .openVPN,
                openVPN: defaultOpenVPN,
                resolved: ConnectionTile.ResolvedConnection(vpnProtocol: .openVPN, transport: "UDP", port: 1197)
            )
            let details = ConnectionTile.Details(settings)

            #expect(details.vpnProtocol == "OpenVPN")
            #expect(details.transport == "UDP")
            #expect(details.port == "1197")
        }

        @Test("A tunnel that didn't report the port or protocol falls back to the selection")
        func partiallyResolved() {
            let settings = ConnectionTile.Settings(
                vpnProtocol: .wireGuard,
                openVPN: defaultOpenVPN,
                resolved: ConnectionTile.ResolvedConnection(vpnProtocol: nil, transport: "UDP", port: nil)
            )
            let details = ConnectionTile.Details(settings)

            #expect(details.vpnProtocol == "WireGuard®")
            #expect(details.port == "1337")
        }
    }

    @MainActor
    final class ConnectionTileDependencySpy {
        var settings = ConnectionTile.Settings(vpnProtocol: .wireGuard, openVPN: defaultOpenVPN)

        /// Each `yield()` is one settings or status change. Buffered, so a test can yield before the
        /// stream effect starts listening.
        let settingsUpdates: AsyncStream<Void>.Continuation
        private let settingsUpdateStream: AsyncStream<Void>

        init() {
            (settingsUpdateStream, settingsUpdates) = AsyncStream.makeStream()
        }

        func makeDependencies() -> ConnectionTile.Dependencies {
            .init(
                currentSettings: { [self] in settings },
                settingsUpdates: { [settingsUpdateStream] in settingsUpdateStream }
            )
        }
    }

    @MainActor
    struct ConnectionTileStoreTests {

        private let spy = ConnectionTileDependencySpy()

        private func makeStore() -> TestStore<ConnectionTile.State, ConnectionTile.Action> {
            let initial = ConnectionTile.State(details: ConnectionTile.Details(spy.settings))
            return TestStore(initial: initial, reduce: ConnectionTile.Reducer(dependencies: spy.makeDependencies()).reduce)
        }

        @Test("Appearing reads the settings, then follows their changes")
        func appearing() async throws {
            let sut = makeStore()
            let wireGuard = ConnectionTile.Details(spy.settings)

            sut.send(.onAppear)
            #expect(try #require(await sut.receive()) == .detailsChanged(wireGuard))

            spy.settings = ConnectionTile.Settings(vpnProtocol: .openVPN, openVPN: defaultOpenVPN)
            let openVPN = ConnectionTile.Details(spy.settings)
            spy.settingsUpdates.yield()
            #expect(try #require(await sut.receive()) == .detailsChanged(openVPN))
            #expect(sut.state.details.vpnProtocol == "OpenVPN")

            spy.settings.resolved = ConnectionTile.ResolvedConnection(vpnProtocol: .openVPN, transport: "TCP", port: 443)
            let connected = ConnectionTile.Details(spy.settings)
            spy.settingsUpdates.yield()
            #expect(try #require(await sut.receive()) == .detailsChanged(connected))
            spy.settingsUpdates.finish()
            await sut.finish()

            #expect(sut.state.details == connected)
            #expect(sut.state.details.transport == "TCP")
        }
    }
#endif
