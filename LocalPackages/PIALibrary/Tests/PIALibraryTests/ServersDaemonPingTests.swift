//
//  ServersDaemonPingTests.swift
//  PIALibraryTests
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

import Foundation
import Testing

@testable import PIALibrary

/// Which servers a refresh pings. Each case gives the daemon its own database, configuration and
/// server provider, so it never touches the shared `Client` state other suites replace in parallel.
@Suite("ServersDaemon pings")
final class ServersDaemonPingTests {
    /// The failures a download can end with. Before KM-19988 only `.noRegions` pinged the cached
    /// servers; a failed Dedicated IP fetch now throws instead of returning them, so every failure must.
    enum FailedDownload: CaseIterable {
        case noRegions
        case unexpectedReply
        case unauthorized

        var error: ClientError {
            switch self {
            case .noRegions: .noRegions
            case .unexpectedReply: .unexpectedReply
            case .unauthorized: .unauthorized
            }
        }
    }

    private let suiteName = "ServersDaemonPingTests.\(UUID().uuidString)"
    private let database: Client.Database
    private let configuration = Client.Configuration()
    private let serverProvider: DefaultServerProvider
    private let pinged = PingRecorder()

    init() {
        database = Client.Database(plain: UserDefaultsStore(group: suiteName), secure: StubSecureStore())
        database.transient.vpnStatus = .disconnected
        database.transient.isNetworkReachable = true
        configuration.enablesServerPings = true
        serverProvider = DefaultServerProvider(
            dedicatedIPServerMapper: ServerProviderFactory.makeDedicatedIPServerMapper(),
            database: database
        )
        serverProvider.currentServers = [makeServer("cached")]
    }

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
    }

    @Test("Pings the current servers when the download fails", arguments: FailedDownload.allCases)
    func pingsTheCurrentServersAfterAFailedDownload(failure: FailedDownload) async {
        let daemon = makeDaemon { (nil, failure.error) }

        await #expect(throws: failure.error) {
            try await daemon.forceUpdates()
        }

        #expect(await pinged.waitForFirstPing() == ["cached"])
        await daemon.reset()
    }

    @Test("Pings the downloaded servers when the download succeeds")
    func pingsTheDownloadedServers() async throws {
        let downloaded = makeServer("downloaded")
        let daemon = makeDaemon { ([downloaded], nil) }

        try await daemon.forceUpdates()

        #expect(await pinged.waitForFirstPing() == ["downloaded"])
        await daemon.reset()
    }

    @Test("Does not ping while the VPN is connected")
    func skipsPingsWhileConnected() async {
        database.transient.vpnStatus = .connected
        let daemon = makeDaemon { (nil, ClientError.unexpectedReply) }

        await #expect(throws: ClientError.unexpectedReply) {
            try await daemon.forceUpdates()
        }

        #expect(await pinged.waitForFirstPing(timeout: 0.5) == nil)
        await daemon.reset()
    }

    private func makeDaemon(download: @escaping ServersDaemon.DownloadServers) -> ServersDaemon {
        ServersDaemon(
            downloadServers: download,
            // Parks the update loop that `forceUpdates` starts; `reset()` cancels it.
            sleep: { _ in try? await Task.sleep(nanoseconds: .max) },
            ping: { [pinged] servers in await pinged.record(servers) },
            database: database,
            configuration: configuration,
            serverProvider: serverProvider
        )
    }

    private func makeServer(_ identifier: String) -> Server {
        Server(
            serial: "",
            name: identifier,
            country: "us",
            hostname: "\(identifier).invalid",
            pingAddress: nil,
            regionIdentifier: identifier
        )
    }
}

/// Records each ping pass by the identifiers of its servers. The daemon pings from a task it does
/// not await, so the tests wait for the first pass.
private actor PingRecorder {
    private var passes: [[String]] = []

    func record(_ servers: [Server]) {
        passes.append(servers.map(\.identifier))
    }

    func waitForFirstPing(timeout: TimeInterval = 2) async -> [String]? {
        let deadline = Date().addingTimeInterval(timeout)
        while passes.isEmpty, Date() < deadline {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        return passes.first
    }
}
