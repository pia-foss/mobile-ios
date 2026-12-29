//
//  KapePlatformSDKTunnelProfile.swift
//  PIALibrary
//
//  Created by Diego Trevisan on 09.06.26.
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

import NetworkExtension

private let log = PIALogger.logger(for: KapePlatformSDKTunnelProfile.self)

public final class KapePlatformSDKTunnelProfile: NetworkExtensionProfile {
    private let bundleIdentifier: String

    /// App-group UserDefaults, the source of all user-set connection config read by this profile.
    /// Internal (not private) so the per-protocol extensions in `+WireGuard`/`+OpenVPN` can read it.
    /// Resolved on each read rather than stored: `UserDefaults` isn't `Sendable`, and instances of
    /// one suite share the same preferences cache.
    var sharedDefaults: UserDefaults {
        return UserDefaults(suiteName: AppConstants.appGroup) ?? .standard
    }

    public static let vpnType: String = "PlatformSDK"

    public static var isTunnel: Bool {
        return true
    }

    public var providerBundleIdentifier: String? {
        return bundleIdentifier
    }

    private let nativeManager = Mutex<NETunnelProviderManager?>(nil)

    /// Counts the calls to `disconnect()`, so a `connect` in progress can tell it was given up on.
    /// `Client.configuration.disconnectedManually` can't: `VPNDaemon` clears it as soon as the
    /// tunnel is down, before the waiting `connect` resumes.
    @MainActor private var disconnectCount = 0

    /// The save of a `connect` in progress. It turns on-demand on, so `disconnect()` has to turn it
    /// off after it: saved the other way round, iOS brings the tunnel back up on its own.
    @MainActor private var connectSave: Task<Void, Error>?

    public var native: Any? {
        get {
            return nativeManager.withLock { $0 }
        }
        set {
            nativeManager.withLock { $0 = newValue as? NETunnelProviderManager }
        }
    }

    public var connectionDate: Date? {
        guard let native = native as? NETunnelProviderManager else { return nil }
        return native.connection.connectedDate
    }

    public init(bundleIdentifier: String) {
        self.bundleIdentifier = bundleIdentifier
    }

    public func generatedProtocol(withConfiguration configuration: VPNConfiguration) -> NEVPNProtocol {
        let proto = NETunnelProviderProtocol()
        proto.providerBundleIdentifier = self.bundleIdentifier
        // The PlatformSDK extension reads all connection parameters from PIATunnelSharedState,
        // not from providerConfiguration. serverAddress is set to empty; endpoints are
        // resolved in PIAEndpointRepository from the shared state written in doSave.
        proto.serverAddress = ""
        return proto
    }

    @MainActor
    public func prepare() async throws {
        _ = try await find()
    }

    @MainActor
    public func save(withConfiguration configuration: VPNConfiguration, force: Bool) async throws {
        let vpn = try await find()
        try await doSave(vpn, withConfiguration: configuration, force: force)
    }

    @MainActor
    public func doSave(_ vpn: NEVPNManager, withConfiguration configuration: VPNConfiguration, force: Bool) async throws {
        try configure(vpn, withConfiguration: configuration, force: force)
        try await vpn.saveToPreferences()
        // A failed reload leaves the saved configuration in place, so it doesn't fail the save.
        try? await vpn.loadFromPreferences()
    }

    /// Applies `configuration` to `vpn` and writes the tunnel's shared state, without saving to
    /// the system preferences. The synchronous half of `doSave`, so tests can check it without a
    /// Network Extension to save to.
    func configure(_ vpn: NEVPNManager, withConfiguration configuration: VPNConfiguration, force: Bool) throws {
        let protocolConfiguration = generatedProtocol(withConfiguration: configuration)
        vpn.protocolConfiguration = protocolConfiguration

        //        vpn.localizedDescription = "[PlatformSDK] \(configuration.name)"
        vpn.localizedDescription = configuration.name

        let isTunnelLiveOrStarting = Client.providers.vpnProvider.isVPNConnected || force
        vpn.isOnDemandEnabled = isTunnelLiveOrStarting ? configuration.isOnDemand : false

        try writeSharedState(withConfiguration: configuration)

        // VPN Kill Switch (Settings → Privacy Features) integration.
        // The toggle is `Client.preferences.isPersistentConnection`, surfaced here as
        // `configuration.isOnDemand`. PIA implements the kill switch via on-demand — exactly like
        // the IKEv2 / OpenVPN / WireGuard profiles do (NetworkExtensionProfile.doSave): when it is
        // on, `applyOnDemandRules` installs a catch-all `NEOnDemandRuleConnect`, so iOS keeps the
        // VPN required, re-establishes it if it drops, and holds back un-tunneled traffic until the
        // tunnel is up. `isOnDemandEnabled` (set above) gates this.
        applyOnDemandRules(to: vpn, force: force, configuration: configuration)

        #if os(iOS)
            // Keep `includeAllNetworks` OFF — it is NOT how PIA implements the kill switch (see the
            // on-demand wiring above). Setting it ON (the OS-level "no exceptions" kill switch)
            // prevents iOS from doing a seamless interface handover: on a wifi↔cellular switch the
            // tunnel is forced to tear down and re-establish on the new interface, and because every
            // non-tunnel packet is blocked during that window connectivity is lost and often never
            // recovers. The SDK's `.standard` kill switch maps to `includeAllNetworks = false` for
            // the same reason, and PIA's existing OpenVPN/WireGuard profiles force it off for these
            // protocols too. Roaming recovery is handled inside the extension by KapePathReconnector.
            // Local-network access stays available.
            vpn.protocolConfiguration?.includeAllNetworks = false
            vpn.protocolConfiguration?.excludeLocalNetworks = true
        #endif

        vpn.isEnabled = true
    }

    @MainActor
    public func connect(withConfiguration configuration: VPNConfiguration) async throws {
        let initialDisconnectCount = disconnectCount
        let vpn = try await find()

        let currentStatus = vpn.connection.status
        log.debug("[PlatformSDK] connect — current status: \(currentStatus.descriptionForLog)")

        // If the tunnel is already active, ask the running extension to switch to the new
        // server in place (see PIAPacketTunnelProvider.handleAppMessage) instead of stopping
        // and relaunching the Network Extension process. Only the shared-state write
        // (`writeSharedState`) is needed for this — the extension resolves its endpoints from
        // PIATunnelSharedState, not from `protocolConfiguration` — so we deliberately skip
        // `doSave`'s `vpn.saveToPreferences`/`loadFromPreferences`.
        switch currentStatus {
        case .connected, .connecting, .reasserting:
            try writeSharedState(withConfiguration: configuration)
            log.debug("[PlatformSDK] connect — switching location on the active tunnel")
            try sendSwitchLocationMessage(to: vpn)
            return
        default:
            break
        }

        guard disconnectCount == initialDisconnectCount else {
            log.debug("[PlatformSDK] connect — not saving, a disconnect was requested meanwhile")
            return
        }
        let save = Task { try await doSave(vpn, withConfiguration: configuration, force: true) }
        connectSave = save
        try await save.value

        await waitForTeardown(of: vpn.connection)

        // Never bring the tunnel back up against a disconnect that arrived in the meantime.
        guard disconnectCount == initialDisconnectCount else {
            log.debug("[PlatformSDK] connect — abandoning the tunnel start, a disconnect was requested meanwhile")
            return
        }

        do {
            let session = vpn.connection as? NETunnelProviderSession
            try session?.startTunnel(options: nil)
            log.debug("[PlatformSDK] connect — tunnel start issued")
        } catch {
            log.error("[PlatformSDK] connect — startTunnel threw: \(error)")
            throw error
        }
    }

    /// Writes the tunnel's connection target and credentials to `PIATunnelSharedState` — the only
    /// input a live `switchLocation` needs, since the extension resolves its endpoints from here,
    /// not from `protocolConfiguration`. Touches only the app-owned config slice, so the server cache
    /// and the tunnel's write-back need neither carrying forward nor protecting from this write.
    private func writeSharedState(withConfiguration configuration: VPNConfiguration) throws {
        let server = connectableServer(for: configuration.server)
        let tunnelProtocol = desiredTunnelProtocol()

        // Obtain OpenVPN settings but if it fails, only throw if the desired protocol is OpenVPN
        var openVPN: PIATunnelSharedState.OpenVPNSettings?
        do {
            openVPN = try openVPNSettings(for: server)
        } catch {
            guard tunnelProtocol != .openVPN else {
                throw error
            }
            log.error("[PlatformSDK] OpenVPN settings unavailable (\(error.localizedDescription)) — not required by \(tunnelProtocol.rawValue), continuing without them")
        }

        // Obtain WireGuard settings but if it fails, only throw if the desired protocol is WireGuard
        var wireGuard: PIATunnelSharedState.WireGuardSettings?
        do {
            wireGuard = try wireGuardSettings(for: server)
        } catch {
            guard tunnelProtocol != .wireGuard else {
                throw error
            }
            log.error("[PlatformSDK] WireGuard settings unavailable (\(error.localizedDescription)) — not required by \(tunnelProtocol.rawValue), continuing without them")
        }

        // Only reachable under `.automatic`: an explicit selection has already thrown its own,
        // more specific error above.
        guard openVPN != nil || wireGuard != nil else {
            log.error("[PlatformSDK] neither protocol has usable credentials — not writing connection inputs")
            throw TunnelSettingsError.noProtocolAvailable
        }

        // Automatic selection: `configuration.server` is already resolved to the best server, so a
        // nil `preferredServer` — not `server.isAutomatic` — is the reliable signal. A nil
        // `selectedLocationId` makes the extension fan out across all servers, fastest first
        // (`PIAEndpointRepository.generateConfigurations`). A DIP target is never automatic.
        let isAutomaticSelection = server.dipToken == nil && Client.preferences.preferredServer == nil

        PIATunnelSharedState.writeConnectionInputs(
            selectedLocationId: isAutomaticSelection ? nil : server.identifier,
            selectedDipServer: server.dipToken != nil ? server : nil,
            selectedProtocol: tunnelProtocol,
            openVPN: openVPN ?? PIATunnelSharedState.OpenVPNSettings(),
            wireGuard: wireGuard ?? PIATunnelSharedState.WireGuardSettings(),
            geoCountryCode: Client.database.plain.geoCountryCode
        )
    }

    /// Fire-and-forget: the extension sends no reply to `switchLocation`.
    private func sendSwitchLocationMessage(to vpn: NETunnelProviderManager) throws {
        guard let session = vpn.connection as? NETunnelProviderSession else {
            return
        }
        do {
            let data = try JSONEncoder().encode(PIAPacketTunnelRequest.switchLocation)
            try session.sendProviderMessage(data, responseHandler: nil)
            log.debug("[PlatformSDK] connect — switchLocation message sent")
        } catch {
            log.error("[PlatformSDK] connect — switchLocation send failed: \(error)")
            throw error
        }
    }

    @MainActor
    public func disconnect() async throws {
        disconnectCount += 1
        // Its failure is reported by the `connect` that started it.
        _ = await connectSave?.result
        let vpn = try await find()

        // prevent reconnection
        vpn.isOnDemandEnabled = false

        // Stop the tunnel even when the save fails, then report the failure.
        defer {
            vpn.connection.stopVPNTunnel()
        }
        try await vpn.saveToPreferences()
    }

    @MainActor
    public func updatePreferences() async throws {
        log.debug("[PlatformSDK] updatePreferences() — skipped (no-op, changes applied by connect)")
    }

    @MainActor
    public func remove() async throws {
        // Nothing to remove when the configurations can't be loaded.
        guard let vpn = try? await find() else {
            return
        }
        try await vpn.removeFromPreferences()
    }

    // MARK: - Helpers

    /// Resolves the concrete server the tunnel should connect to.
    ///
    /// The "Automatic" region — and the first-launch state where the user has never picked a region
    /// then taps Connect — is represented by a sentinel server (`Server.automatic`, identifier
    /// `"auto"`) that is not part of the real server list, so the extension can't match it and would
    /// resolve no endpoints. In that case connect to the fastest server we know of (the lowest
    /// measured ping, via `bestServer`), falling back to the first available server. A Dedicated IP
    /// target is always concrete, so it passes through untouched.
    private func connectableServer(for server: Server) -> Server {
        if server.dipToken != nil {
            return server
        }

        let servers = Client.providers.serverProvider.currentServers
        let isConcrete = servers.contains { $0.identifier == server.identifier && $0.dipToken == nil }
        if isConcrete {
            return server
        }

        // Automatic / unresolved selection: prefer the fastest server, then any non-offline one.
        return Client.providers.serverProvider.bestServer ?? servers.first { !$0.offline } ?? server
    }

    /// Maps the user's selected VPN protocol to the protocol the PlatformSDK tunnel should run.
    /// OpenVPN maps to `.openVPN`, WireGuard to `.wireGuard`, automatic to `.automatic`. Legacy
    /// IKEv2 — which the PlatformSDK tunnel cannot run — and any unrecognised value fall back to
    /// `.automatic`, the default (the app also migrates such users off IKEv2; this is the defensive
    /// fallback). The work runs in the PlatformSDK extension (Kape SDK), which supports OpenVPN and
    /// WireGuard on both iOS and tvOS — so this mapping is platform-agnostic and does not gate on
    /// `os(iOS)`.
    private func desiredTunnelProtocol() -> PIATunnelSharedState.TunnelProtocol {
        switch KapePlatformSDKVPNType(rawValue: Client.preferences.vpnType) {
        case .openVPN:
            return .openVPN
        case .wireGuard:
            return .wireGuard
        case .automatic:
            return .automatic
        case .iKEv2, nil:
            return .automatic
        }
    }

    /// The user's custom DNS resolvers for the given VPN type (the Settings → Network choice),
    /// empty when they kept the PIA default (server-pushed DNS). iOS-only feature; tvOS has no UI.
    ///
    /// Read from the same app-group preferences that hold every other tunnel setting. Installs that
    /// chose their DNS before those keys existed are backfilled once at launch
    /// (`Bootstrapper.migrateLegacyCustomDNSIfNeeded`), so there is no need to consult the legacy
    /// custom-configuration maps here.
    func customDnsServers(forVPNType vpnType: KapePlatformSDKVPNType) -> [String] {
        switch vpnType {
        case .wireGuard:
            return Client.preferences.wireGuardDnsServers
        default:
            return Client.preferences.openVPNDnsServers
        }
    }

    /// Resolves the tunnel manager and binds it as ``native``.
    ///
    /// Only for paths that take ownership of the tunnel (connect, disconnect, save, prepare,
    /// remove). ``native`` is shared state — `DefaultVPNProvider` reconciles status
    /// against it and `VPNDaemon` reads it while folding the extension's write-back into
    /// `transient.vpnStatus` — and every call rebinds it to a fresh manager instance. A read-only
    /// path that binds here keeps moving that state underneath the connection it is reporting on;
    /// the dashboard polls data usage on every status change, which is enough to strand the app on
    /// a stale status. Such callers use the static lookup below instead.
    @MainActor
    func find() async throws -> NETunnelProviderManager {
        do {
            let vpn = try await KapePlatformSDKTunnelProfile.find(withBundleIdentifier: bundleIdentifier)
            native = vpn
            return vpn
        } catch {
            native = nil
            throw error
        }
    }

    /// Pure lookup: resolves the tunnel manager without touching ``native``.
    ///
    /// Internal rather than private so the read-only IPC paths in `+IPC.swift` can use it in place
    /// of ``find``, which would rebind ``native``.
    static func find(withBundleIdentifier identifier: String?) async throws -> NETunnelProviderManager {
        let managers = try await NETunnelProviderManager.loadAllFromPreferences()

        let platformSDKManagers = managers.filter { manager in
            (manager.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == identifier
        }

        // Prefer an already-running manager so we adopt the live tunnel; otherwise take the first.
        let foundVPN =
            platformSDKManagers.first { manager in
                switch manager.connection.status {
                case .connected, .connecting, .reasserting, .disconnecting:
                    return true
                default:
                    return false
                }
            } ?? platformSDKManagers.first

        return foundVPN ?? NETunnelProviderManager()
    }
}
