//
//  LegacyVPNProfilesMock.swift
//  PIA VPN-tvOSTests
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation

@testable import PIA_VPN_tvOS

final class LegacyVPNProfilesMock: LegacyVPNProfilesType, @unchecked Sendable {

    var isVPNConnectedResult = false
    // When set, the read waits for `answerPendingIsVPNConnected(_:)`, so a test can drive the timeout.
    var withholdsIsVPNConnectedAnswer = false
    private var pendingIsVPNConnectedAnswer: CheckedContinuation<Bool, Never>?
    private(set) var isVPNConnectedCalledAttempt = 0

    func isVPNConnected() async -> Bool {
        isVPNConnectedCalledAttempt += 1

        guard !withholdsIsVPNConnectedAnswer else {
            return await withCheckedContinuation { pendingIsVPNConnectedAnswer = $0 }
        }

        return isVPNConnectedResult
    }

    func answerPendingIsVPNConnected(_ isConnected: Bool) {
        pendingIsVPNConnectedAnswer?.resume(returning: isConnected)
        pendingIsVPNConnectedAnswer = nil
    }

    var removeAllResult = true
    private(set) var removeAllCalledAttempt = 0

    func removeAll() async -> Bool {
        removeAllCalledAttempt += 1
        return removeAllResult
    }
}
