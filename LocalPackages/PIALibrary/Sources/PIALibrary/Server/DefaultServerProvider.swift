//
//  DefaultServerProvider.swift
//  PIALibrary
//
//  Created by Davide De Rosa on 12/11/17.
//  Copyright © 2020 Private Internet Access, Inc.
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

private let log = PIALogger.logger(for: DefaultServerProvider.self)

public final class DefaultServerProvider: ServerProvider, ConfigurationAccess, DatabaseAccess, PreferencesAccess, WebServicesAccess, WebServicesConsumer {

    private let customWebServices: WebServices?
    private let dedicatedIPServerMapper: DedicatedIPServerMapperType
    /// `Client.Database` isn't `Sendable` yet, and the shared `Client.database` this stands in for is
    /// read from any thread the same way. Making the stores thread-safe is KM-20436.
    nonisolated(unsafe) private let database: Client.Database?

    init(webServices: WebServices? = nil, dedicatedIPServerMapper: DedicatedIPServerMapperType, database: Client.Database? = nil) {
        customWebServices = webServices
        self.dedicatedIPServerMapper = dedicatedIPServerMapper
        self.database = database
    }

    var accessedDatabase: Client.Database {
        database ?? Client.database
    }

    // MARK: ServerProvider

    public var currentServersConfiguration: ServersBundle.Configuration {
        return accessedDatabase.transient.serversConfiguration
    }

    public var historicalServers: [Server] {
        if let dipTokens = dipTokens {
            return accessedDatabase.plain.historicalServers.filter({ $0.dipToken == nil || dipTokens.contains($0.dipToken ?? "") })
        }
        return accessedDatabase.plain.historicalServers
    }

    public var currentServers: [Server] {
        get {
            return accessedDatabase.plain.cachedServers
        }
        set {
            updateCurrentServers { servers in
                servers = newValue
                return true
            }
        }
    }

    /// The one way this provider writes the server list. `body` runs under the store's lock, so it
    /// must not touch the provider or the store; the notification is posted after the lock is out.
    @discardableResult private func updateCurrentServers(_ body: (inout [Server]) -> Bool) -> Bool {
        var updatedServers: [Server]?
        accessedDatabase.plain.mutateCachedServers { servers in
            guard body(&servers) else { return false }
            updatedServers = servers
            return true
        }

        guard let updatedServers else {
            log.debug("Current servers unchanged")
            return false
        }

        log.debug("Current servers updated to \(updatedServers.count), posting the update notification")
        Macros.postNotification(.PIAServerDidUpdateCurrentServers, [.servers: updatedServers])
        return true
    }

    public var bestServer: Server? {
        var bestIdentifier: String?
        var bestResponseTime: Int = .max

        //        for (identifier, history) in accessedDatabase.plain.pingsServerIdentifier {
        //            guard let avg = history.avg() else {
        //                continue
        //            }
        //            guard (avg < bestResponseTime) else {
        //                continue
        //            }
        for server in currentServers {
            guard let responseTime = accessedDatabase.plain.ping(forServerIdentifier: server.identifier) else {
                continue
            }
            guard (responseTime < bestResponseTime) else {
                continue
            }
            //            if let automaticIdentifiers = accessedDatabase.transient.serversConfiguration.automaticIdentifiers {
            //                guard automaticIdentifiers.contains(server.identifier) else {
            //                    continue
            //                }
            //            }
            guard server.isAutoRegion else {
                continue
            }

            // GEO servers can't autoconnect
            guard !server.geo else {
                continue
            }

            bestIdentifier = server.identifier
            bestResponseTime = responseTime
        }
        guard let _ = bestIdentifier else {
            return nil
        }
        return find(withIdentifier: bestIdentifier!)
    }

    public var targetServer: Server {
        get throws {
            guard let server = resolvedTargetServer else {
                reloadBundledServersIfEmpty()
                // Re-resolve: the preferred/last-connected region may now be found in the
                // freshly-reloaded cache, instead of falling back to an arbitrary server.
                guard let fallbackServer = resolvedTargetServer ?? currentServers.first else {
                    log.error("No servers available")
                    throw ClientError.noServersAvailable
                }
                return fallbackServer
            }
            return server
        }
    }

    private var resolvedTargetServer: Server? {
        accessedPreferences.preferredServer ?? bestServer ?? accessedDatabase.plain.lastConnectedRegion
    }

    private func reloadBundledServersIfEmpty() {
        // `loadLocalJSON` re-checks emptiness under the store's lock.
        guard currentServers.isEmpty, let bundledServersJSON = accessedConfiguration.bundledServersJSON else {
            return
        }
        loadLocalJSON(fromJSON: bundledServersJSON)
    }

    public var dipTokens: [String]? {
        return accessedDatabase.secure.dipTokens()
    }

    public func loadLocalJSON(fromJSON jsonData: Data) {
        guard let bundle = ServersBundle.parse(from: jsonData) else {
            return
        }
        if let configuration = bundle.configuration {
            accessedDatabase.transient.serversConfiguration = configuration
        }
        let didLoad = updateCurrentServers { servers in
            guard servers.isEmpty else { return false }
            servers = bundle.servers
            return true
        }

        if didLoad {
            Task {
                await ServersPinger.shared.ping(withDestinations: currentServers)
            }
        }
    }

    public func download() async throws(ClientError) -> [Server] {
        let bundle = try await webServices.downloadServers()
        if let configuration = bundle.configuration {
            accessedDatabase.transient.serversConfiguration = configuration
        }

        guard let tokens = accessedDatabase.secure.dipTokens(), !tokens.isEmpty else {
            // No readable tokens can just mean a locked keychain.
            applyKeepingCachedDIPServers(bundle)
            return currentServers
        }

        let dedicatedIPServers: [Server]
        do throws(ClientError) {
            let dedicatedIPs = try await webServices.dedicatedIPs(tokens: tokens)
            dedicatedIPServers = try dedicatedIPServerMapper.map(dedicatedIps: dedicatedIPs).get()
        } catch {
            // A failing DIP request must not hold back the downloaded server list.
            applyKeepingCachedDIPServers(bundle)
            if error == .unauthorized {
                await logOutAfterUnauthorizedDedicatedIPs()
            }
            throw error
        }

        var allServers = bundle.servers
        for server in dedicatedIPServers where !bundle.servers.contains(where: { $0.dipToken == server.dipToken }) {
            allServers.append(server)
        }

        currentServers = allServers
        PIATunnelSharedState.updateServers(currentServers)
        return currentServers
    }

    /// Applies the bundle without the DIP servers, which it never carries, so keep the cached ones.
    /// `removeDIPToken` prunes the released ones.
    private func applyKeepingCachedDIPServers(_ bundle: ServersBundle) {
        updateCurrentServers { servers in
            servers = bundle.servers + servers.filter { $0.dipToken != nil }
            return true
        }
        PIATunnelSharedState.updateServers(currentServers)
    }

    @MainActor
    private func logOutAfterUnauthorizedDedicatedIPs() async {
        log.error("Get DIPs failed with unauthorized error. Logging out...")
        await Client.providers.accountProvider.logout()
        Macros.postNotification(.PIAUnauthorized)
    }

    public func activateDIPToken(_ token: String) async throws(ClientError) -> Server {
        guard Client.providers.accountProvider.isLoggedIn else {
            log.error("Client not logged in when activating DIP token.")
            throw .unauthorized
        }

        let dedicatedIPs = try await webServices.dedicatedIPs(tokens: [token])
        let servers = try dedicatedIPServerMapper.map(dedicatedIps: dedicatedIPs).get()

        guard let first = servers.first, let status = first.dipStatus else {
            log.warning("No servers returned or no DIP status")
            throw .unexpectedReply
        }

        log.debug("Got DIP server id \(first.identifier) with status: \(status)")

        guard status == .active else {
            return first
        }

        updateCurrentServers { currentServers in
            guard !currentServers.contains(where: { $0.dipToken == first.dipToken }) else { return false }
            log.debug("Adding DIP server to current servers")
            currentServers.append(contentsOf: servers)
            return true
        }

        return first
    }

    public func removeDIPToken(_ dipToken: String) {
        guard Client.providers.accountProvider.isLoggedIn else {
            log.error("Client not logged in when removing DIP token.")
            return
        }
        accessedDatabase.secure.remove(dipToken)

        if accessedDatabase.plain.preferredServer?.dipToken == dipToken {
            log.info("Removed DIP server was selected, falling back to automatic")
            accessedDatabase.plain.preferredServer = nil
        }

        // Writes unconditionally: callers rely on the notification even when the token was absent.
        updateCurrentServers { servers in
            servers = servers.filter { $0.dipToken != dipToken }
            return true
        }
    }

    public func handleDIPTokenExpiration(dipToken: String) async throws(ClientError) {
        guard Client.providers.accountProvider.isLoggedIn else {
            log.error("Client not logged in when handling DIP token expiration.")
            throw .unauthorized
        }

        do throws(ClientError) {
            try await webServices.renewDedicatedIP(token: dipToken)
        } catch {
            log.error("Renewing DIP token failed: \(error.localizedDescription)")
            throw error
        }
    }

    public func find(where predicate: (Server) -> Bool) -> Server? {
        return currentServers.first(where: predicate)
    }

    public func resetCurrentServers() {
        currentServers = []
    }
    // MARK: WebServicesConsumer

    var webServices: WebServices {
        return customWebServices ?? accessedWebServices
    }
}

extension Server: DatabaseAccess {

    /// Returns last ping response in milliseconds. Requires `Library` subspec.
    public var pingTime: Int? {
        return accessedDatabase.plain.ping(forServerIdentifier: identifier)
    }
}
