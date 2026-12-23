//
//  VPNAction.swift
//  PIALibrary
//
//  Created by Davide De Rosa on 12/24/17.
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

/// Command pattern for prioritized and descriptive VPN operations.
public protocol VPNAction {

    /// The priority to order this action against.
    var priority: Int { get }

    /// If `true`, this action doesn't require the VPN to be restarted.
    var canRetainConnection: Bool { get }

    /**
     Executes the action and potentially kills the active VPN connection.

     - Seealso: `canRetainConnection`
     */
    @MainActor
    func execute() async throws
}

final class VPNActionReinstall: VPNAction, ProvidersAccess {
    let priority = 20

    let canRetainConnection = true

    @MainActor
    func execute() async throws {
        let vpn = accessedProviders.vpnProvider
        if vpn.isVPNConnected {
            try await vpn.install(force: true)
        } else {
            try await vpn.updatePreferences()
        }
    }
}

final class VPNActionDisconnectAndReinstall: VPNAction, ProvidersAccess {
    let priority = 30

    let canRetainConnection = false

    @MainActor
    func execute() async throws {
        let vpn = accessedProviders.vpnProvider
        try await vpn.install(force: true)
        guard vpn.vpnStatus != .disconnected else {
            return
        }
        try await vpn.connect()
    }
}
