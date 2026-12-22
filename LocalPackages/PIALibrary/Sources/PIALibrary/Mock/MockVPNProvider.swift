//
//  MockVPNProvider.swift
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

/// Simulates VPN-related operations
public final class MockVPNProvider: VPNProvider, ConfigurationAccess, DatabaseAccess {

    /// Fakes the public IP address.
    public var mockPublicIP: String? = "192.168.12.78"

    /// Fakes the VPN IP address.
    public var mockVpnIP: String? = "4.4.4.4"

    /// :nodoc:
    public init() {
    }

    // MARK: VPNProvider

    /// :nodoc:
    public var currentVPNType: String {
        return "Mock"
    }

    /// :nodoc:
    public var vpnStatus: VPNStatus {
        get {
            return accessedDatabase.transient.vpnStatus
        }
        set {
            accessedDatabase.transient.vpnStatus = newValue
        }
    }

    /// :nodoc:
    public var profileServer: Server? {
        return nil
    }

    public var connectionDate: Date? { nil }

    /// :nodoc:
    public func prepare() {
        accessedDatabase.transient.isNetworkReachable = true
        accessedDatabase.transient.isInternetReachable = true
        accessedDatabase.plain.publicIP = mockPublicIP
        accessedDatabase.transient.vpnIP = mockVpnIP

        Macros.postNotification(.PIADaemonsDidUpdateVPNStatus)
    }

    /// :nodoc:
    public func install(force forceInstall: Bool) async throws {
    }

    /// :nodoc:
    public func obtainVPNPermission() async throws {
    }

    /// :nodoc:
    public func uninstall() async throws {
    }

    /// :nodoc:
    public func uninstallAll() {
    }

    /// :nodoc:
    @MainActor
    public func connect() async throws {
        vpnStatus = .connected
        Macros.postNotification(.PIADaemonsDidUpdateConnectivity)
    }

    /// :nodoc:
    @MainActor
    public func disconnect() async throws {
        vpnStatus = .disconnected
        Macros.postNotification(.PIADaemonsDidUpdateConnectivity)
    }

    /// :nodoc:
    @MainActor
    public func updatePreferences() async throws {
        Macros.postNotification(.PIADaemonsDidUpdateConnectivity)
    }

    /// :nodoc:
    @MainActor
    public func reconnect(after delay: Int?, forceDisconnect: Bool = false) async throws {
        vpnStatus = .disconnecting
        try? await Task.sleep(nanoseconds: 200 * 1_000_000)

        vpnStatus = .disconnected
        Macros.postNotification(.PIADaemonsDidUpdateConnectivity)

        let reconnectionDelay = delay ?? accessedConfiguration.vpnReconnectionDelay
        try? await Task.sleep(nanoseconds: UInt64(reconnectionDelay) * 1_000_000)

        vpnStatus = .connected
        Macros.postNotification(.PIADaemonsDidUpdateConnectivity)
    }

    /// :nodoc:
    public func dataUsage() async throws -> Usage? {
        throw ClientError.unsupported
    }

    /// :nodoc:
    public func requestTunnelLog() async throws -> String? {
        throw ClientError.unsupported
    }
}
