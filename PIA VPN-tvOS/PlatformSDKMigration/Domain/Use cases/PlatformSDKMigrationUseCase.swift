//
//  PlatformSDKMigrationUseCase.swift
//  PIA VPN-tvOS
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

private let log = PIALogger.logger(for: PlatformSDKMigrationUseCase.self)

protocol PlatformSDKMigrationUseCaseType: Sendable {
    var shouldUsePlatformSDKTunnel: Bool { get }

    @MainActor
    func shouldConfirmMigration() async -> Bool
    func confirmMigration()
    /// Returns the running cleanup, or `nil` when there is nothing to clean up. Bootstrap does not
    /// wait for it; tests do.
    @discardableResult
    func cleanupLegacyVPNProfilesIfNeeded() -> Task<Void, Never>?
}

final class PlatformSDKMigrationUseCase: PlatformSDKMigrationUseCaseType, @unchecked Sendable {

    private let legacyVPNProfiles: LegacyVPNProfilesType
    private let appPreferences: AppPreferencesType
    private let accountProvider: AccountProvider
    private let connectVPN: @Sendable () async -> Void
    private let vpnStatusTimeout: TimeInterval
    /// The VPN status read by the consent check. It keeps running past the check's timeout, because
    /// the cleanup still needs to know whether there was a tunnel to restore.
    @MainActor private var connectionReading: Task<Bool, Never>?

    init(
        legacyVPNProfiles: LegacyVPNProfilesType,
        appPreferences: AppPreferencesType,
        accountProvider: AccountProvider,
        connectVPN: @escaping @Sendable () async -> Void,
        vpnStatusTimeout: TimeInterval = 3
    ) {
        self.legacyVPNProfiles = legacyVPNProfiles
        self.appPreferences = appPreferences
        self.accountProvider = accountProvider
        self.connectVPN = connectVPN
        self.vpnStatusTimeout = vpnStatusTimeout
    }

    // MARK: - Consent

    var shouldUsePlatformSDKTunnel: Bool {
        appPreferences.didConfirmPlatformSDKMigration
    }

    @MainActor
    func shouldConfirmMigration() async -> Bool {
        guard !appPreferences.didCleanupLegacyVPNProfiles else {
            appPreferences.didConfirmPlatformSDKMigration = true
            return false
        }

        let didAlreadyConfirm = appPreferences.didConfirmPlatformSDKMigration

        let reading = Task { [legacyVPNProfiles] in
            await legacyVPNProfiles.isVPNConnected()
        }
        connectionReading = reading

        // The caller holds the splash screen until this answers, and the read can stall.
        guard let isConnected = await reading.value(within: vpnStatusTimeout) else {
            log.error("shouldConfirmMigration: timed out, staying on the legacy profile")
            return false
        }

        guard !didAlreadyConfirm else {
            return false
        }

        guard isConnected else {
            log.info("shouldConfirmMigration: no live tunnel, migrating without asking")
            appPreferences.didConfirmPlatformSDKMigration = true
            return false
        }

        return true
    }

    func confirmMigration() {
        log.info("confirmMigration: user confirmed the migration to the PlatformSDK tunnel")
        appPreferences.didConfirmPlatformSDKMigration = true
    }

    // MARK: - Migrating to the PlatformSDK tunnel

    /// One-time removal of the legacy IKEv2 VPN configuration, so the PlatformSDK tunnel starts
    /// from a clean slate.
    @discardableResult
    func cleanupLegacyVPNProfilesIfNeeded() -> Task<Void, Never>? {
        guard shouldUsePlatformSDKTunnel, !appPreferences.didCleanupLegacyVPNProfiles else {
            return nil
        }

        // Every migrating install starts on automatic negotiation, whatever it had selected before:
        // a protocol picked for the legacy stack says nothing about what works best on the new one.
        let editable = Client.preferences.editable()
        editable.vpnType = KapePlatformSDKVPNType.automatic.rawValue
        editable.commit()

        return Task { @MainActor in
            // The reading taken before bootstrap is what counts: registering the PlatformSDK
            // profile may already have taken the legacy tunnel down. A late reading still counts.
            let wasConnected = await connectionReading?.value(within: vpnStatusTimeout) ?? false

            let didRemove = await legacyVPNProfiles.removeAll()

            log.info("cleanupLegacyVPNProfiles: removed: \(didRemove), connected: \(wasConnected)")
            appPreferences.didCleanupLegacyVPNProfiles = didRemove

            // Migrating disconnects a user who had a live tunnel, so put it back up.
            guard wasConnected, accountProvider.isLoggedIn else {
                return
            }

            await connectVPN()
        }
    }
}
