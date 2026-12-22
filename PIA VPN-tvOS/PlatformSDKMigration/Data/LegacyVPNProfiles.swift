//
//  LegacyVPNProfiles.swift
//  PIA VPN-tvOS
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation
import NetworkExtension
import PIALibrary

private let log = PIALogger.logger(for: LegacyVPNProfiles.self)

final class LegacyVPNProfiles: LegacyVPNProfilesType {

    private static let liveVPNStatuses: [NEVPNStatus] = [.connected, .connecting, .reasserting]

    func isVPNConnected() async -> Bool {
        let managers = try? await NETunnelProviderManager.loadAllFromPreferences()
        let isTunnelProviderConnected =
            managers?.contains { manager in
                !Self.isPlatformSDKTunnel(manager) && Self.liveVPNStatuses.contains(manager.connection.status)
            } == true

        guard !isTunnelProviderConnected else {
            return true
        }

        let ikEv2Manager = NEVPNManager.shared()
        try? await ikEv2Manager.loadFromPreferences()
        return Self.liveVPNStatuses.contains(ikEv2Manager.connection.status)
    }

    /// Removes the legacy IKEv2 configuration from the personal-VPN slot.
    ///
    /// `IKEv2Profile` is gone with the rest of the legacy stack (KM-18239), so this delegates to
    /// `LegacyVPNConfigurationCleanup` — shared with the iOS app, which needs the same personal-slot
    /// removal as one half of its wider prune. That helper already treats "no configuration
    /// installed" as success and never writes the app's VPN status, so the missing-configuration and
    /// re-read fallbacks this method used to need are handled inside it.
    func removeAll() async -> Bool {
        await LegacyVPNConfigurationCleanup.remove()
    }

    private static func isPlatformSDKTunnel(_ manager: NETunnelProviderManager) -> Bool {
        let providerBundleIdentifier = (manager.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier
        return providerBundleIdentifier == AppConstants.Extensions.tunnelPlatformSDKTvOSBundleIdentifier
    }

}
