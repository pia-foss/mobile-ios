//
//  MemoryStore.swift
//  PIALibrary
//
//  Created by Davide De Rosa on 12/14/17.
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

private let log = PIALogger.logger(for: MemoryStore.self)

/// Read and written from any thread: the daemons, the VPN provider and the UI.
final class MemoryStore: TransientStore, ConfigurationAccess, Sendable {

    private struct State {
        var serversConfiguration: ServersBundle.Configuration?
        var vpnStatus: VPNStatus = .disconnected
        var isNetworkReachable = false
        var isInternetReachable = true
        var vpnIP: String?
        var activeVPNProfile: VPNProfile?
    }

    private let state = Mutex(State())

    // MARK: Server

    var serversConfiguration: ServersBundle.Configuration {
        get {
            return state.withLock { $0.serversConfiguration } ?? accessedConfiguration.defaultServersConfiguration
        }
        set {
            state.withLock { $0.serversConfiguration = newValue }
        }
    }

    // MARK: VPN

    var activeVPNProfile: VPNProfile? {
        get {
            return state.withLock { $0.activeVPNProfile }
        }
        set {
            state.withLock { $0.activeVPNProfile = newValue }
        }
    }

    var vpnStatus: VPNStatus {
        get {
            return state.withLock { $0.vpnStatus }
        }
        set {
            let oldValue = state.withLock { state in
                let oldValue = state.vpnStatus
                state.vpnStatus = newValue
                return oldValue
            }
            guard newValue != oldValue else {
                return
            }
            // Posted after unlocking, so an observer that reads the store again doesn't deadlock.
            log.debug("VPN status: \(oldValue) -> \(newValue)")
            Macros.postNotification(
                .PIADaemonsDidUpdateVPNStatus,
                [
                    .vpnStatus: newValue
                ])
        }
    }

    // MARK: Connectivity

    var isNetworkReachable: Bool {
        get {
            return state.withLock { $0.isNetworkReachable }
        }
        set {
            state.withLock { $0.isNetworkReachable = newValue }
        }
    }

    var isInternetReachable: Bool {
        get {
            return state.withLock { $0.isInternetReachable }
        }
        set {
            state.withLock { $0.isInternetReachable = newValue }
        }
    }

    var vpnIP: String? {
        get {
            return state.withLock { $0.vpnIP }
        }
        set {
            state.withLock { $0.vpnIP = newValue }
            log.debug("Did set \(#function): \(newValue ?? "nil")")
            Macros.postNotification(.PIADaemonsDidUpdateConnectivity)
        }
    }

    // MARK: Reset

    func reset() {
        state.withLock { $0 = State() }
    }
}
