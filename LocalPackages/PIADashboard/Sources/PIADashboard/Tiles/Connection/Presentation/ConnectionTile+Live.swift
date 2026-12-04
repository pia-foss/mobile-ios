//
//  ConnectionTile+Live.swift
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

    extension ConnectionTile.Dependencies {

        @MainActor
        public static var live: Self {
            Self(
                currentSettings: {
                    let preferences = Client.preferences
                    let connection = Client.providers.vpnProvider.actualConnection
                    return ConnectionTile.Settings(
                        vpnProtocol: KapePlatformSDKVPNType(rawValue: preferences.vpnType)?.tileProtocol,
                        openVPN: ConnectionTile.OpenVPNSettings(
                            transport: preferences.openVPNSocketType,
                            port: preferences.openVPNPort,
                            cipher: preferences.openVPNCipher ?? AppConstants.OpenVPNCrypto.default.rawValue,
                            auth: preferences.openVPNAuth ?? AppConstants.OpenVPNCrypto.defaultAuth
                        ),
                        resolved: connection.map {
                            ConnectionTile.ResolvedConnection(
                                vpnProtocol: $0.vpnType?.tileProtocol,
                                transport: $0.transport.rawValue.uppercased(),
                                port: $0.port
                            )
                        }
                    )
                },
                settingsUpdates: {
                    // The tunnel writes the connection it resolved after connecting, apart from the VPN
                    // status changes, and signals it across processes.
                    PIATunnelSignal.startObserving()
                    let names: [Notification.Name] = [
                        .PIASettingsHaveChanged,
                        .PIAQuickSettingsHaveChanged,
                        .PIADaemonsDidUpdateVPNStatus,
                        PIATunnelSignal.sharedStateDidChange.notificationName
                    ]
                    // A burst of notifications needs only one more read.
                    return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
                        let tasks = names.map { name in
                            Task {
                                for await _ in NotificationCenter.default.notifications(named: name) {
                                    continuation.yield()
                                }
                            }
                        }
                        continuation.onTermination = { _ in tasks.forEach { $0.cancel() } }
                    }
                }
            )
        }
    }

    extension KapePlatformSDKVPNType {
        fileprivate var tileProtocol: ConnectionTile.VPNProtocol? {
            switch self {
            case .wireGuard: .wireGuard
            case .openVPN: .openVPN
            case .automatic: .automatic
            case .iKEv2: nil
            }
        }
    }
#endif
