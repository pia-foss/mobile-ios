//
//  VPNProfile.swift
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

/// Abstract representation of a VPN profile, which is the typical VPN entity on Apple platforms. This entity is meant for advanced use, it's suggested to use a `VPNProvider` to control a VPN connection.
public protocol VPNProfile: AnyObject, Sendable {

    /// An unique string associated with this kind of profiles.
    static var vpnType: String { get }

    /// Returns `true` if the profile is a custom tunnel implementation.
    static var isTunnel: Bool { get }

    /// The IP address associated with this profile, if any.
    var serverAddress: String? { get }

    /// The underlying native profile implementation.
    var native: Any? { get }

    /// The connection date time, if connected. Otherwise nil.
    var connectionDate: Date? { get }

    /// Prepares the profile for use, like synchronizing with the current VPN status
    /// and making sure that the profile is not corrupt.
    ///
    /// Returns once the profile has finished loading its own NetworkExtension configuration, at
    /// which point `native` is set and its `connection.status` reflects PIA's own VPN. Throws if
    /// the configuration could not be loaded, in which case `native` must not be trusted.
    @MainActor
    func prepare() async throws

    /**
     Saves the profile to the device with a new configuration.

     - Parameter configuration: The `VPNConfiguration` to commit.
     - Parameter force: If `true`, it will enforce the save operation.
     */
    @MainActor
    func save(withConfiguration configuration: VPNConfiguration, force: Bool) async throws

    /**
     Connects the VPN via this profile with a specified configuration, which is saved right before the connection attempt.

     - Parameter configuration: The `VPNConfiguration` to commit.
     - Seealso: `VPNProfile.save(...)`
     */
    @MainActor
    func connect(withConfiguration configuration: VPNConfiguration) async throws

    /// Disconnects from the VPN.
    @MainActor
    func disconnect() async throws

    /// Update preferences from the VPN.
    @MainActor
    func updatePreferences() async throws

    /// Removes the profile from the device.
    @MainActor
    func remove() async throws

    /// Requests the debug log of the VPN profile, or `nil` when the tunnel has none to give.
    @MainActor
    func requestLog() async throws -> String?

    /// Requests the data usage of the VPN profile, or `nil` when the tunnel has none to give.
    @MainActor
    func requestDataUsage() async throws -> Usage?

}

extension VPNProfile {
    var vpnType: String {
        return type(of: self).vpnType
    }

    var isTunnel: Bool {
        return type(of: self).isTunnel
    }
}
