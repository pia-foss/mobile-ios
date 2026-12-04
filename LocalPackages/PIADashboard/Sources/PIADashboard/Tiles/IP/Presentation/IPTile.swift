//
//  IPTile.swift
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

    /// The tile that shows the public IP and, while connected, the VPN IP.
    public enum IPTile {

        public struct Addresses: Equatable, Sendable {
            public var publicIP: String?
            /// Only set while the VPN is connected.
            public var vpnIP: String?

            public init(publicIP: String? = nil, vpnIP: String? = nil) {
                self.publicIP = publicIP
                self.vpnIP = vpnIP
            }
        }

        public struct State: Equatable {
            public var addresses: Addresses

            public init(addresses: Addresses = Addresses()) {
                self.addresses = addresses
            }
        }

        public enum Action: Equatable {
            case onAppear
            case addressesChanged(Addresses)
        }

        public struct Dependencies: Sendable {
            public var currentAddresses: @MainActor () -> Addresses
            /// Emits whenever the connectivity daemon finds new addresses.
            public var addressUpdates: @MainActor () -> AsyncStream<Addresses>

            public init(
                currentAddresses: @MainActor @escaping () -> Addresses,
                addressUpdates: @MainActor @escaping () -> AsyncStream<Addresses>
            ) {
                self.currentAddresses = currentAddresses
                self.addressUpdates = addressUpdates
            }
        }
    }
#endif
