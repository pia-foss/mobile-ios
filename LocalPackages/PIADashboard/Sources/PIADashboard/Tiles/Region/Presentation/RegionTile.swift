//
//  RegionTile.swift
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
    import PIALocalizations

    /// The tile that shows the VPN server and where it is on a map, and opens the region list when tapped.
    public enum RegionTile {

        public struct Location: Equatable, Sendable {
            public var latitude: Double
            public var longitude: Double

            public init(latitude: Double, longitude: Double) {
                self.latitude = latitude
                self.longitude = longitude
            }
        }

        public struct Server: Equatable, Sendable {
            public var name: String
            public var isGeo: Bool
            /// Only set for a dedicated IP server.
            public var dedicatedIP: String?
            public var location: Location?

            public init(name: String, isGeo: Bool = false, dedicatedIP: String? = nil, location: Location? = nil) {
                self.name = name
                self.isGeo = isGeo
                self.dedicatedIP = dedicatedIP
                self.location = location
            }
        }

        public enum Status: Equatable, Sendable {
            case disconnected
            case connecting
            case connected
            case disconnecting
        }

        public struct Connection: Equatable, Sendable {
            /// The server the tunnel connected to, else the selected one; `nil` for Automatic.
            public var server: Server?
            /// The server Automatic connected to.
            public var automaticServerName: String?
            public var status: Status

            public init(server: Server? = nil, automaticServerName: String? = nil, status: Status = .disconnected) {
                self.server = server
                self.automaticServerName = automaticServerName
                self.status = status
            }
        }

        public struct State: Equatable {
            public var connection: Connection

            public init(connection: Connection = Connection()) {
                self.connection = connection
            }
        }

        public enum Action: Equatable {
            case onAppear
            case connectionChanged(Connection)
            case tapped
        }

        public struct Dependencies: Sendable {
            public var currentConnection: @MainActor () -> Connection
            /// Fires whenever the server or the VPN status may have changed.
            public var connectionUpdates: @MainActor () -> AsyncStream<Void>
            public var openRegionList: @MainActor () -> Void

            public init(
                currentConnection: @MainActor @escaping () -> Connection,
                connectionUpdates: @MainActor @escaping () -> AsyncStream<Void>,
                openRegionList: @MainActor @escaping () -> Void
            ) {
                self.currentConnection = currentConnection
                self.connectionUpdates = connectionUpdates
                self.openRegionList = openRegionList
            }
        }
    }

    extension RegionTile.Connection {
        /// The server's name, "Automatic (Server)" while Automatic is connected, or the transition in progress.
        public var title: String {
            switch status {
            case .connecting: return L10n.Dashboard.Vpn.connecting
            case .disconnecting: return L10n.Dashboard.Vpn.disconnecting
            case .connected, .disconnected: break
            }
            if let server {
                return server.name
            }
            if status == .connected, let automaticServerName {
                return "\(L10n.Global.automatic) (\(automaticServerName))"
            }
            return L10n.Global.automatic
        }
    }
#endif
