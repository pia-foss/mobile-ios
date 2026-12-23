//
//  Bootstrapper+PlatformSDKMigration.swift
//  PIA VPN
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

import Foundation
import NetworkExtension
import PIALibrary

private let log = PIALogger.logger(for: Bootstrapper.self)

/// Migration between the legacy VPN profiles and the PlatformSDK tunnel.
extension Bootstrapper {

    // MARK: - Constants

    private static let liveVPNStatuses: [NEVPNStatus] = [.connected, .connecting, .reasserting]
    private static let vpnStatusTimeout: TimeInterval = 3
    private static let reconnectAfterCleanupLoadingTimeout: DispatchTimeInterval = .seconds(10)

    // MARK: - Consent

    /// Only ask for migration consent when a legacy tunnel was previously connected.
    /// The user is informed there will be a short connection interruption.
    @MainActor
    func shouldConfirmPlatformSDKMigration() async -> Bool {
        guard !AppPreferences.shared.didConfirmPlatformSDKMigration else {
            log.info("shouldConfirmPlatformSDKMigration: not asking, already confirmed")
            return false
        }

        guard !AppPreferences.shared.didCleanupLegacyVPNProfiles, AppPreferences.shared.wasLaunched else {
            log.info("shouldConfirmPlatformSDKMigration: migrating without asking, didCleanup: \(AppPreferences.shared.didCleanupLegacyVPNProfiles), wasLaunched: \(AppPreferences.shared.wasLaunched)")
            AppPreferences.shared.didConfirmPlatformSDKMigration = true
            return false
        }

        // The caller holds the launch screen until this answers, and the read below can stall.
        // Timing out answers "no": this launch skips the prune and asks again next time.
        let reading = Task { @MainActor in
            await Self.loadIsVPNConnected()
        }

        guard let isConnected = await reading.value(within: Self.vpnStatusTimeout) else {
            log.error("shouldConfirmPlatformSDKMigration: timed out, deferring the legacy cleanup")
            Task { @MainActor in
                let isConnected = await reading.value
                log.info("shouldConfirmPlatformSDKMigration: status arrived after the timeout, connected: \(isConnected)")
            }
            return false
        }

        guard isConnected else {
            log.info("shouldConfirmPlatformSDKMigration: no live or on-demand tunnel, cleaning up without asking")
            AppPreferences.shared.didConfirmPlatformSDKMigration = true
            return false
        }

        log.info("shouldConfirmPlatformSDKMigration: live or on-demand tunnel, asking for consent")
        return true
    }

    func confirmPlatformSDKMigration() {
        log.info("confirmPlatformSDKMigration: user confirmed the migration to the PlatformSDK tunnel")
        AppPreferences.shared.didConfirmPlatformSDKMigration = true
    }

    // MARK: - Migrating to the PlatformSDK tunnel

    /// One-time deletion of every VPN configuration this app owns, so the PlatformSDK tunnel starts
    /// from a clean slate.
    ///
    /// The PlatformSDK profile is registered unconditionally; this prune is what the consent notice
    /// gates, because it disconnects a live legacy tunnel. `SceneDelegate` resolves the consent
    /// before `startApp()` runs bootstrap, so by the time this is called the answer is always in.
    func cleanupLegacyVPNProfilesIfNeeded() {
        guard AppPreferences.shared.didConfirmPlatformSDKMigration, !AppPreferences.shared.didCleanupLegacyVPNProfiles else {
            log.info("cleanupLegacyVPNProfiles: skipped, didConfirm: \(AppPreferences.shared.didConfirmPlatformSDKMigration), didCleanup: \(AppPreferences.shared.didCleanupLegacyVPNProfiles)")
            return
        }

        // Every migrating install starts on automatic negotiation, whatever it had selected before:
        // a protocol picked for the legacy stack says nothing about what works best on the new one.
        let editable = Client.preferences.editable()
        editable.vpnType = KapePlatformSDKVPNType.automatic.rawValue
        editable.commit()

        Task { @MainActor in
            await removeLegacyVPNProfiles()
        }
    }

    @MainActor
    private func removeLegacyVPNProfiles() async {
        let wasConnected = await Self.loadIsVPNConnected()

        let managers: [NETunnelProviderManager]
        do {
            managers = try await NETunnelProviderManager.loadAllFromPreferences()
        } catch {
            // Retried on the next launch when the configurations cannot be read.
            log.error("cleanupLegacyVPNProfiles: could not load the VPN configurations (\(error.localizedDescription)), retrying on the next launch")
            return
        }

        log.info("cleanupLegacyVPNProfiles: removing \(managers.count) VPN configuration(s), connected: \(wasConnected)")

        // The IKEv2 configuration sits in the non-tunnel-provider slot, which the load above never
        // returns. Shared with tvOS, which has only this half.
        async let didRemoveLegacyIKEv2 = LegacyVPNConfigurationCleanup.remove()

        for manager in managers {
            manager.connection.stopVPNTunnel()
            try? await manager.removeFromPreferences()
        }

        // Re-read instead of trusting the removals: bootstrap reinstalls the PlatformSDK
        // configuration on this launch, so anything else left is a failed removal.
        let remaining = try? await NETunnelProviderManager.loadAllFromPreferences()
        let didRemoveTunnelProviders = remaining?.allSatisfy { manager in
            (manager.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == AppConstants.Extensions.tunnelPlatformSDKBundleIdentifier
        }
        let didRemoveIKEv2 = await didRemoveLegacyIKEv2

        log.info("cleanupLegacyVPNProfiles: removal verified, tunnel providers: \(didRemoveTunnelProviders == true), IKEv2: \(didRemoveIKEv2), remaining: \(remaining?.count ?? -1)")

        // The re-read above cannot see the personal VPN slot, so the IKEv2 result has to be carried
        // in: without it a failed IKEv2 removal would still be recorded as a completed migration and
        // never retried.
        AppPreferences.shared.didCleanupLegacyVPNProfiles = (didRemoveTunnelProviders == true) && didRemoveIKEv2

        // Deleting a live tunnel's configuration disconnects the user.
        guard wasConnected, Client.providers.accountProvider.isLoggedIn else {
            log.info("cleanupLegacyVPNProfiles: not reconnecting, wasConnected: \(wasConnected), isLoggedIn: \(Client.providers.accountProvider.isLoggedIn)")
            return
        }

        await reconnectAfterCleanup()
    }

    /// Reconnects once the tunnel can authenticate. A Dedicated IP server cached by a build before
    /// 3.36 keeps its token but not `dipUsername`, the WireGuard credential, until the first server
    /// download maps it again. Connecting before that fails ahead of the VPN permission prompt.
    @MainActor
    private func reconnectAfterCleanup() async {
        while Self.targetServerLacksDedicatedIPCredentials() {
            log.info("cleanupLegacyVPNProfiles: waiting for the server list to restore the Dedicated IP credentials")

            let dashboard = RootCoordinator.shared.dashboard
            dashboard?.showLoadingAnimation()

            // The loading locks the UI: release it if the server list is slow, the reconnect keeps waiting.
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.reconnectAfterCleanupLoadingTimeout) {
                dashboard?.hideLoadingAnimation()
            }

            for await _ in NotificationCenter.default.notifications(named: .PIAServerDidUpdateCurrentServers) {
                break
            }
            dashboard?.hideLoadingAnimation()

            // The user may have connected, or logged out, while the list was refreshing.
            guard Client.providers.accountProvider.isLoggedIn, Client.providers.vpnProvider.vpnStatus == .disconnected else {
                log.info("cleanupLegacyVPNProfiles: server list updated, not reconnecting, isLoggedIn: \(Client.providers.accountProvider.isLoggedIn), vpnStatus: \(Client.providers.vpnProvider.vpnStatus)")
                return
            }
        }

        let targetServer = try? Client.providers.serverProvider.targetServer
        log.info("cleanupLegacyVPNProfiles: reconnecting, dedicated IP: \(targetServer?.dipToken != nil)")
        do {
            try await Client.providers.vpnProvider.connect()
        } catch {
            log.error("cleanupLegacyVPNProfiles: could not reconnect (\(error.localizedDescription))")
        }
    }

    /// A Dedicated IP server cached by a build before 3.36 has its token but not yet its credential.
    @MainActor
    private static func targetServerLacksDedicatedIPCredentials() -> Bool {
        guard let targetServer = try? Client.providers.serverProvider.targetServer else {
            return false
        }

        return targetServer.dipToken != nil && (targetServer.dipUsername?.isEmpty ?? true)
    }

    // MARK: - Helpers

    private static let lastKnownVpnStatusKey = "LastKnownVPNStatus"

    /// Reads the NE preferences rather than `VPNProvider.isVPNConnected`, so it works before
    /// bootstrap, and covers the IKEv2 slot that `loadAllFromPreferences` never returns.
    /// Counts a configuration armed for on-demand as connected, see `isConnectedOrOnDemand(_:)`.
    @MainActor
    static func loadIsVPNConnected() async -> Bool {
        let sharedDefaults = UserDefaults(suiteName: AppConstants.appGroup) ?? .standard
        let wasLastKnownConnected = sharedDefaults.string(forKey: lastKnownVpnStatusKey) == VPNStatus.connected.rawValue

        guard !wasLastKnownConnected else {
            log.info("loadIsVPNConnected: last known status is connected")
            return true
        }

        let managers: [NETunnelProviderManager]
        do {
            managers = try await NETunnelProviderManager.loadAllFromPreferences()
        } catch {
            log.error("loadIsVPNConnected: could not load the VPN configurations (\(error.localizedDescription))")
            managers = []
        }
        log.info("loadIsVPNConnected: \(managers.count) configuration(s)\(managers.map { "\n  \(describeForLog($0))" }.joined())")

        guard !managers.contains(where: isConnectedOrOnDemand) else {
            return true
        }

        let ikEv2Manager = NEVPNManager.shared()
        try? await ikEv2Manager.loadFromPreferences()
        log.info("loadIsVPNConnected: IKEv2 \(describeForLog(ikEv2Manager))")
        return isConnectedOrOnDemand(ikEv2Manager)
    }

    /// A manual disconnect turns on-demand off, so an enabled configuration still armed for it
    /// belongs to a user who meant to stay connected, even when the tunnel is down at launch (seen
    /// on iOS 15 after the app update: `disconnected`, enabled, on-demand on).
    private static func isConnectedOrOnDemand(_ manager: NEVPNManager) -> Bool {
        return liveVPNStatuses.contains(manager.connection.status) || (manager.isEnabled && manager.isOnDemandEnabled)
    }

    private static func describeForLog(_ manager: NEVPNManager) -> String {
        let bundleIdentifier = (manager.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier ?? "none"
        return "\(bundleIdentifier) status: \(describeForLog(manager.connection.status)), enabled: \(manager.isEnabled), onDemand: \(manager.isOnDemandEnabled)"
    }

    private static func describeForLog(_ status: NEVPNStatus) -> String {
        switch status {
        case .invalid: return "invalid"
        case .disconnected: return "disconnected"
        case .connecting: return "connecting"
        case .connected: return "connected"
        case .reasserting: return "reasserting"
        case .disconnecting: return "disconnecting"
        @unknown default: return "unknown(\(status.rawValue))"
        }
    }
}
