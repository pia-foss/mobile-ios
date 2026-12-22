//
//  VPNProvider.swift
//  PIALibrary
//
//  Created by Davide De Rosa on 12/13/17.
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

/// Business interface related to the VPN connection.
public protocol VPNProvider: AnyObject {

    /// The current VPN type to determine the `VPNProfile` that this provider controls.
    ///
    /// - Seealso: `VPNProfile.vpnType`
    var currentVPNType: String { get }

    /// The `VPNStatus` of the current profile.
    var vpnStatus: VPNStatus { get }

    /// The `Server` associated with the current profile.
    var profileServer: Server? { get }

    /// The connection date time, if connected. Otherwise nil.
    var connectionDate: Date? { get }

    /// What the PlatformSDK tunnel is *actually* running this session, as reported by the tunnel —
    /// the resolved protocol, server, and transport (e.g. under "Automatic"). `nil` when there is no
    /// active PlatformSDK session; callers fall back to the user's selection per field.
    ///
    /// - Seealso: `ActualConnection`
    var actualConnection: ActualConnection? { get }

    /**
     Prepares the provider for VPN operations. Normally invoked when initializing the library.
     */
    func prepare() throws

    /**
     Installs the profile as per `currentVPNType`.

     Returns without saving anything when the VPN is not connected and the install is not
     forced: the profile is saved on the next `connect()` instead.

     - Parameter forceInstall: Force the install of the profile.
     */
    @MainActor
    func install(force forceInstall: Bool) async throws

    /**
     Obtains the one-time OS VPN permission by saving a profile to the system
     preferences. Unlike `install(force:)`, this succeeds even when the server
     list has not been downloaded yet (a placeholder endpoint is used); the real
     target server is resolved and re-saved on the next `connect()`.
     */
    @MainActor
    func obtainVPNPermission() async throws

    /// Uninstalls the current profile.
    @MainActor
    func uninstall() async throws

    /**
     Uninstalls all known profiles.
     */
    func uninstallAll()

    /// Connects to the VPN.
    @MainActor
    func connect() async throws

    /// Disconnects from the VPN.
    @MainActor
    func disconnect() async throws

    /// Update preferences from the VPN.
    @MainActor
    func updatePreferences() async throws

    /**
     Reconnects to the VPN.

     - Parameter delay: The delay in milliseconds after which the reconnection is issue.
     - Parameter forceDisconnect: Boolean to indicate if we want to disconnect the VPN before reconnect..
     */
    @MainActor
    func reconnect(after delay: Int?, forceDisconnect: Bool) async throws

    /// The usage information associated with the current VPN connection, or `nil` when the
    /// tunnel has none to give.
    @MainActor
    func dataUsage() async throws -> Usage?

    /**
     Requests the active tunnel's own debug log (distinct from the app-process log in
     `PIALogHandler`). Best-effort: returns `nil` when the tunnel can't produce a log (e.g.
     disconnected), and throws when there is no active profile.
     */
    @MainActor
    func requestTunnelLog() async throws -> String?

}

public extension VPNProvider {
    /// Applies the currently-selected server to the tunnel. When disconnected, `connect()` starts
    /// the tunnel on the selected server; when active, it routes to an in-place `switchLocation`
    /// on the live tunnel — no teardown.
    ///
    /// Use this for region changes. It is distinct from `reconnect(forceDisconnect:)`, which callers
    /// should keep using for changes that must reconfigure the NEVPNManager (protocol, Kill Switch,
    /// leak protection) and therefore need a full disconnect + `doSave`.
    @MainActor
    func changeServer() async throws {
        try await connect()
    }

    /// Default: no tunnel-reported value. Providers that run through the PlatformSDK tunnel override.
    var actualConnection: ActualConnection? { nil }
}

extension VPNProvider {

    /// Shortcut for `(vpnStatus == .connected)`.
    public var isVPNConnected: Bool {
        return (vpnStatus == .connected)
    }
}
