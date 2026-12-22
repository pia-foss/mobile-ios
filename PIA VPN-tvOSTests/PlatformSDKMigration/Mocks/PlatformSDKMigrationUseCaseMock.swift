//
//  PlatformSDKMigrationUseCaseMock.swift
//  PIA VPN-tvOSTests
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation

@testable import PIA_VPN_tvOS

final class PlatformSDKMigrationUseCaseMock: PlatformSDKMigrationUseCaseType, @unchecked Sendable {

    var shouldUsePlatformSDKTunnel = true

    var shouldConfirmMigrationResult = false
    // When set, the check never answers, so a test can assert what the app does while it is
    // still in flight.
    var withholdsShouldConfirmMigrationAnswer = false
    private var pendingConfirmationCheck: CheckedContinuation<Void, Never>?
    private(set) var shouldConfirmMigrationCalledAttempt = 0

    @MainActor
    func shouldConfirmMigration() async -> Bool {
        shouldConfirmMigrationCalledAttempt += 1

        guard !withholdsShouldConfirmMigrationAnswer else {
            // Kept rather than dropped, so the runtime does not report a leaked continuation.
            await withCheckedContinuation { pendingConfirmationCheck = $0 }
            return false
        }

        return shouldConfirmMigrationResult
    }

    private(set) var confirmMigrationCalledAttempt = 0

    func confirmMigration() {
        confirmMigrationCalledAttempt += 1
    }

    private(set) var cleanupLegacyVPNProfilesIfNeededCalledAttempt = 0

    @discardableResult
    func cleanupLegacyVPNProfilesIfNeeded() -> Task<Void, Never>? {
        cleanupLegacyVPNProfilesIfNeededCalledAttempt += 1
        return nil
    }
}
