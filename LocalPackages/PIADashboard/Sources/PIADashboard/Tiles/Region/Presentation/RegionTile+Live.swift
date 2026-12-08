//
//  RegionTile+Live.swift
//  PIADashboard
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
    import Foundation
    import PIALibrary

    extension RegionTile.Dependencies {

        @MainActor
        public static func live(openRegionList: @MainActor @escaping () -> Void) -> Self {
            Self(
                currentConnection: {
                    let vpn = Client.providers.vpnProvider
                    // What the tunnel resolved (e.g. the fastest region under Automatic) wins over the selection.
                    let server = vpn.actualConnection?.server ?? Client.preferences.preferredServer
                    let status = RegionTile.Status(vpn.vpnStatus)
                    let automaticServer =
                        server == nil && status == .connected
                        ? try? vpn.profileServer ?? Client.providers.serverProvider.targetServer
                        : nil
                    return RegionTile.Connection(
                        server: server.map(RegionTile.Server.init),
                        automaticServerName: automaticServer?.name,
                        status: status
                    )
                },
                connectionUpdates: {
                    // The tunnel writes the server it connected to apart from the VPN status changes.
                    PIATunnelSignal.startObserving()
                    return NotificationCenter.default.updates(
                        named: .PIAServerHasBeenUpdated,
                        .PIADaemonsDidUpdateVPNStatus,
                        PIATunnelSignal.sharedStateDidChange.notificationName
                    )
                },
                openRegionList: openRegionList
            )
        }
    }

    extension RegionTile.Server {
        fileprivate init(_ server: PIALibrary.Server) {
            let latitude = server.latitude.flatMap(Double.init)
            let longitude = server.longitude.flatMap(Double.init)
            let location: RegionTile.Location? =
                if let latitude, let longitude { .init(latitude: latitude, longitude: longitude) } else { nil }
            self.init(
                name: server.name,
                isGeo: server.geo,
                dedicatedIP: server.dipToken == nil ? nil : server.wireGuardAddressesForUDP?.first?.ip ?? "",
                location: location
            )
        }
    }

    extension RegionTile.Status {
        fileprivate init(_ status: VPNStatus) {
            switch status {
            case .connected: self = .connected
            case .connecting: self = .connecting
            case .disconnecting: self = .disconnecting
            case .disconnected, .unknown: self = .disconnected
            }
        }
    }
#endif
