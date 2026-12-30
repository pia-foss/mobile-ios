//
//  ServerProviderStub.swift
//  PIA VPN-tvOSTests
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
import PIALibrary

/// A `ServerProvider` for the Dedicated IP tests: activation answers with `activationResult`, and
/// removals are recorded.
final class ServerProviderStub: ServerProvider, @unchecked Sendable {
    var activationResult: Result<Server, ClientError> = .failure(.unexpectedReply)
    var dipTokens: [String]?
    var currentServers: [Server] = []
    private(set) var activatedTokens: [String] = []
    private(set) var removedDIPTokens: [String] = []

    var currentServersConfiguration: ServersBundle.Configuration {
        // Nothing in the Dedicated IP flows reads it, and the type has no public initializer.
        fatalError("ServerProviderStub has no servers configuration")
    }
    var historicalServers: [Server] { [] }
    var bestServer: Server? { nil }

    var targetServer: Server {
        get throws {
            guard let server = currentServers.first else { throw ClientError.noServersAvailable }
            return server
        }
    }

    func loadLocalJSON(fromJSON jsonData: Data) {}

    func download() async throws(ClientError) -> [Server] {
        currentServers
    }

    func find(where predicate: (Server) -> Bool) -> Server? {
        currentServers.first(where: predicate)
    }

    func resetCurrentServers() {
        currentServers = []
    }

    func activateDIPToken(_ token: String) async throws(ClientError) -> Server {
        activatedTokens.append(token)
        return try activationResult.get()
    }

    func removeDIPToken(_ dipToken: String) {
        removedDIPTokens.append(dipToken)
    }

    func handleDIPTokenExpiration(dipToken: String) async throws(ClientError) {}
}
