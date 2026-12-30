//
//  PlatformSDKMigrationFactory.swift
//  PIA VPN-tvOS
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary
import SwiftUI

private let log = PIALogger.logger(for: PlatformSDKMigrationFactory.self)

enum PlatformSDKMigrationFactory {
    static let makePlatformSDKMigrationUseCase: PlatformSDKMigrationUseCaseType = {
        PlatformSDKMigrationUseCase(
            legacyVPNProfiles: LegacyVPNProfiles(),
            appPreferences: AppPreferences.shared,
            accountProvider: SettingsFactory.makeDefaultAccountProvider(),
            connectVPN: {
                Task {
                    do {
                        try await Client.providers.vpnProvider.connect()
                    } catch {
                        log.error("cleanupLegacyVPNProfiles: could not reconnect (\(error.localizedDescription))")
                    }
                }
            }
        )
    }()

    static func makePlatformSDKMigrationView(onConfirm: @escaping () -> Void) -> PlatformSDKMigrationView {
        PlatformSDKMigrationView(onConfirm: onConfirm)
    }
}
