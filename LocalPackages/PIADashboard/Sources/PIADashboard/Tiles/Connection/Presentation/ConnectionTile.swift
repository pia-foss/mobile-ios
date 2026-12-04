//
//  ConnectionTile.swift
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

    /// The tile that lists the protocol, port, transport and crypto of the connection.
    public enum ConnectionTile {

        public enum VPNProtocol: Equatable, Sendable {
            case wireGuard
            case openVPN
            case automatic
        }

        /// The OpenVPN choices in protocol settings.
        public struct OpenVPNSettings: Equatable, Sendable {
            /// `nil` lets the tunnel pick the transport.
            public var transport: String?
            /// `0` lets the tunnel pick the port.
            public var port: Int
            public var cipher: String
            public var auth: String

            public init(transport: String? = nil, port: Int = 0, cipher: String, auth: String) {
                self.transport = transport
                self.port = port
                self.cipher = cipher
                self.auth = auth
            }
        }

        /// What the tunnel actually connected with. Only known while connected.
        public struct ResolvedConnection: Equatable, Sendable {
            /// The protocol picked under Automatic; `nil` when the tunnel didn't say.
            public var vpnProtocol: VPNProtocol?
            /// `UDP` or `TCP`.
            public var transport: String
            public var port: UInt16?

            public init(vpnProtocol: VPNProtocol?, transport: String, port: UInt16?) {
                self.vpnProtocol = vpnProtocol
                self.transport = transport
                self.port = port
            }
        }

        public struct Settings: Equatable, Sendable {
            /// `nil` for a value the app no longer runs, such as IKEv2 before its migration.
            public var vpnProtocol: VPNProtocol?
            public var openVPN: OpenVPNSettings
            public var resolved: ResolvedConnection?

            public init(vpnProtocol: VPNProtocol?, openVPN: OpenVPNSettings, resolved: ResolvedConnection? = nil) {
                self.vpnProtocol = vpnProtocol
                self.openVPN = openVPN
                self.resolved = resolved
            }
        }

        /// The six values the tile shows.
        public struct Details: Equatable, Sendable {
            public var vpnProtocol: String
            public var port: String
            public var authentication: String
            public var encryption: String
            public var transport: String
            public var handshake: String
        }

        public struct State: Equatable {
            public var details: Details

            public init(details: Details) {
                self.details = details
            }
        }

        public enum Action: Equatable {
            case onAppear
            case detailsChanged(Details)
        }

        public struct Dependencies: Sendable {
            public var currentSettings: @MainActor () -> Settings
            /// Fires whenever the settings, the VPN status or the tunnel's resolved connection change.
            public var settingsUpdates: @MainActor () -> AsyncStream<Void>

            public init(
                currentSettings: @MainActor @escaping () -> Settings,
                settingsUpdates: @MainActor @escaping () -> AsyncStream<Void>
            ) {
                self.currentSettings = currentSettings
                self.settingsUpdates = settingsUpdates
            }
        }
    }

    extension ConnectionTile.Details {
        private static let unknown = "---"

        /// While connected the tile shows what the tunnel resolved (WireGuard under Automatic, the UDP or
        /// TCP OpenVPN picked), and otherwise the selected settings.
        init(_ settings: ConnectionTile.Settings) {
            let resolved = settings.resolved
            let shown = resolved?.vpnProtocol ?? settings.vpnProtocol
            let openVPN = settings.openVPN

            vpnProtocol = Self.name(of: settings.vpnProtocol, resolvedAs: resolved?.vpnProtocol)

            switch shown {
            case .wireGuard:
                port = resolved?.port.map(String.init) ?? "1337"
                transport = resolved?.transport ?? "UDP"
                encryption = "ChaCha20"
                authentication = "Poly1305"
                handshake = "Noise_IK"
            case .openVPN:
                let selectedPort = openVPN.transport != nil && openVPN.port > 0 ? "\(openVPN.port)" : L10n.Global.automatic
                port = resolved?.port.map(String.init) ?? selectedPort
                transport = resolved?.transport ?? openVPN.transport ?? L10n.Global.automatic
                encryption = openVPN.cipher
                authentication = openVPN.auth
                // The PlatformSDK tunnel pins the bundled PIA root CA.
                handshake = "RSA-4096"
            case .automatic, nil:
                port = resolved?.port.map(String.init) ?? Self.unknown
                transport = resolved?.transport ?? Self.unknown
                encryption = Self.unknown
                authentication = Self.unknown
                handshake = Self.unknown
            }
        }

        /// Names the resolved protocol under Automatic, e.g. "Automatic (WireGuard®)".
        private static func name(of selected: ConnectionTile.VPNProtocol?, resolvedAs resolved: ConnectionTile.VPNProtocol?) -> String {
            guard let resolved else {
                return name(of: selected)
            }
            guard selected == .automatic else {
                return name(of: resolved)
            }
            return "\(name(of: .automatic)) (\(name(of: resolved)))"
        }

        private static func name(of vpnProtocol: ConnectionTile.VPNProtocol?) -> String {
            switch vpnProtocol {
            case .wireGuard: "WireGuard®"
            case .openVPN: "OpenVPN"
            case .automatic: L10n.Global.automatic
            case nil: unknown
            }
        }
    }
#endif
