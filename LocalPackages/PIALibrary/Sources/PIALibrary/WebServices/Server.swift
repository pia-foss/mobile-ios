//
//  Server.swift
//  PIALibrary
//
//  Created by Davide De Rosa on 12/10/17.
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

/// Possible errors raised when parsing a `Server`.
public enum ServerError: Error {

    /// The server address format is incorrect.
    case addressFormat
}

/// Represents a VPN server.
public final class Server: Sendable {

    /// Serial host
    public let serial: String

    /// Represents a VPN server address endpoint.
    public struct Address: CustomStringConvertible, Sendable {

        /// The endpoint hostname.
        public let hostname: String

        /// The endpoint port.
        public let port: UInt16

        /// :nodoc:
        public init(hostname: String, port: UInt16) {
            self.hostname = hostname
            self.port = port
        }

        /**
         Convenience initializer from compound string.

         - Parameter string: An address string in the "hostname:port" format.
         - Throws `ServerError.addressFormat` if `string` format is incorrect.
         */
        public init(string: String) throws {
            let components = string.components(separatedBy: ":")
            guard (components.count == 2) else {
                throw ServerError.addressFormat
            }
            // TODO: check string format (0-255)(.0-255){3}:(0-65535)
            hostname = components[0]
            guard let port = UInt16(components[1]) else {
                throw ServerError.addressFormat
            }
            self.port = port
        }

        /// :nodoc:
        public var description: String {
            return "\(hostname):\(port)"
        }
    }

    // TODO: remove "unchecked" Sendable
    /// Represents a VPN server IP endpoint.
    public final class ServerAddressIP: Encodable, @unchecked Sendable {

        /// The endpoint ip.
        public let ip: String

        /// The endpoint common name.
        public let cn: String

        /// The server is using the latest OVPN version.
        public let van: Bool

        /// The endpoint port, when the server list carries one (AmneziaWG only).
        public let port: UInt16?

        /// The response time for this address.
        private(set) var responseTime: Int?

        private(set) var available: Bool = true

        public var description: String {
            return "\(ip):0"
        }

        /// :nodoc:
        public init(ip: String, cn: String, van: Bool, port: UInt16? = nil) {
            self.ip = ip
            self.cn = cn
            self.van = van
            self.port = port
        }

        func updateResponseTime(_ time: Int) {
            self.responseTime = time
        }

    }

    /// The server name.
    public let name: String

    /// The server country code.
    public let country: String

    /// The server hostname.
    public let hostname: String

    /// The server identifier.
    public let identifier: String

    /// The server region identifier
    public let regionIdentifier: String

    /// The server is virtually located.
    public let geo: Bool

    /// The server is unavailable.
    public let offline: Bool

    /// The server's latitude.
    public let latitude: String?

    /// The server's longitude.
    public let longitude: String?

    /// The best address for establishing an OpenVPN connection over TCP.
    public let openVPNAddressesForTCP: [ServerAddressIP]?

    /// The best address for establishing an OpenVPN connection over UDP.
    public let openVPNAddressesForUDP: [ServerAddressIP]?

    /// The best server IPs for establishing a WireGuard connection over UDP.
    public let wireGuardAddressesForUDP: [ServerAddressIP]?

    /// The best server IPs for establishing an AmneziaWG connection over UDP.
    public let amneziaAddressesForUDP: [ServerAddressIP]?

    /// The address on which to "ping" the server.
    public let pingAddress: Address?

    /// The meta IP.
    public let meta: ServerAddressIP?

    public let dipExpire: Date?

    /// Dedicated IP token, if any.
    public let dipToken: String?

    public let dipStatus: DedicatedIPStatus?

    public let dipUsername: String?

    /// Whether automatic selection may pick this server (the `auto_region` flag).
    let isAutoRegion: Bool

    /// :nodoc:
    public init(
        serial: String,
        name: String,
        country: String,
        hostname: String,
        openVPNAddressesForTCP: [ServerAddressIP]? = nil,
        openVPNAddressesForUDP: [ServerAddressIP]? = nil,
        wireGuardAddressesForUDP: [ServerAddressIP]? = nil,
        amneziaAddressesForUDP: [ServerAddressIP]? = nil,
        pingAddress: Address?,
        geo: Bool = false,
        offline: Bool = false,
        latitude: String? = nil,
        longitude: String? = nil,
        meta: ServerAddressIP? = nil,
        dipExpire: Date? = nil,
        dipToken: String? = nil,
        dipStatus: DedicatedIPStatus? = nil,
        dipUsername: String? = nil,
        regionIdentifier: String,
        isAutoRegion: Bool = false,
    ) {

        self.serial = serial
        self.name = name
        self.country = country
        self.hostname = hostname
        self.geo = geo
        self.offline = offline
        self.latitude = latitude
        self.longitude = longitude
        self.regionIdentifier = regionIdentifier
        identifier = hostname.components(separatedBy: ".").first ?? ""

        self.openVPNAddressesForTCP = openVPNAddressesForTCP
        self.openVPNAddressesForUDP = openVPNAddressesForUDP
        self.wireGuardAddressesForUDP = wireGuardAddressesForUDP
        self.amneziaAddressesForUDP = amneziaAddressesForUDP

        self.meta = meta
        self.pingAddress = pingAddress

        self.dipExpire = dipExpire
        self.dipToken = dipToken
        self.dipStatus = dipStatus
        self.dipUsername = dipUsername

        self.isAutoRegion = isAutoRegion
    }
}

// MARK: Equatable

extension Server: Equatable {
    public static func == (lhs: Server, rhs: Server) -> Bool {
        return (lhs.identifier == rhs.identifier && lhs.dipToken == rhs.dipToken)
    }
}

// MARK: Hashable

extension Server: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(identifier)
        hasher.combine(dipToken)
    }
}

extension Server {

    public func addresses() -> [ServerAddressIP] {

        switch Client.providers.vpnProvider.currentVPNType {
        case KapePlatformSDKVPNType.openVPN.rawValue:
            return openVPNAddressesForTCP ?? []
        case KapePlatformSDKVPNType.wireGuard.rawValue:
            return wireGuardAddressesForUDP ?? []
        case KapePlatformSDKVPNType.automatic.rawValue:
            // Automatic tries WireGuard first, then OpenVPN (see PIAEndpointRepository); mirror that
            // preference so the region remains pingable/selectable.
            let wireGuard = wireGuardAddressesForUDP ?? []
            let openVPN = openVPNAddressesForUDP ?? []
            return wireGuard.isEmpty ? openVPN : wireGuard
        case "Mock":
            // No protocol is running under the mock provider; surface WireGuard first, like
            // Automatic, so the simulator can still ping and display regions.
            return wireGuardAddressesForUDP ?? openVPNAddressesForUDP ?? []
        default:
            return []
        }

    }

    public func bestAddress() -> ServerAddressIP? {
        addresses().first
    }

    public func hasEndpoints(for vpnType: String) -> Bool {
        switch vpnType {
        case KapePlatformSDKVPNType.openVPN.rawValue:
            return openVPNAddressesForTCP?.isEmpty == false || openVPNAddressesForUDP?.isEmpty == false
        case KapePlatformSDKVPNType.wireGuard.rawValue:
            return wireGuardAddressesForUDP?.isEmpty == false
        case KapePlatformSDKVPNType.automatic.rawValue:
            // Automatic can run over WireGuard or OpenVPN, so the server is usable if it offers
            // endpoints for either protocol.
            return wireGuardAddressesForUDP?.isEmpty == false || openVPNAddressesForTCP?.isEmpty == false || openVPNAddressesForUDP?.isEmpty == false
        case "Mock":  // Simulator
            return true
        default:
            return false
        }
    }
}

extension Server {

    func updateResponseTime(_ time: Int, forAddress address: ServerAddressIP) {
        switch Client.providers.vpnProvider.currentVPNType {
        case KapePlatformSDKVPNType.openVPN.rawValue:
            let serverAddressIP = openVPNAddressesForUDP?.first(where: { $0.ip == address.ip })
            serverAddressIP?.updateResponseTime(time)
        case KapePlatformSDKVPNType.wireGuard.rawValue:
            let serverAddressIP = wireGuardAddressesForUDP?.first(where: { $0.ip == address.ip })
            serverAddressIP?.updateResponseTime(time)
        case KapePlatformSDKVPNType.automatic.rawValue:
            for serverAddressIP in (wireGuardAddressesForUDP ?? []) + (openVPNAddressesForUDP ?? []) where serverAddressIP.ip == address.ip {
                serverAddressIP.updateResponseTime(time)
            }
        default:
            break
        }
    }

}
