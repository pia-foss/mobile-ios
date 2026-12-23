//
//  ProtectedDataGate.swift
//  PIA VPN
//
//  Created by Mario on 22/10/26.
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

import PIALibrary
import UIKit

private let log = PIALogger.logger(for: ProtectedDataGate.self)

/// Defers work until first unlock, before which the keychain and `UserDefaults` read as empty.
@MainActor
final class ProtectedDataGate {

    private let isProtectedDataAvailable: @MainActor () -> Bool
    private let notificationCenter: NotificationCenter

    init(
        isProtectedDataAvailable: @escaping @MainActor () -> Bool = { UIApplication.shared.isProtectedDataAvailable },
        notificationCenter: NotificationCenter = .default
    ) {
        self.isProtectedDataAvailable = isProtectedDataAvailable
        self.notificationCenter = notificationCenter
    }

    /// Returns once protected data is readable: straight away if it already is, otherwise at the
    /// first unlock.
    func waitUntilAvailable() async {
        // Subscribed before the check, so an unlock landing in between is not missed.
        let unlocks = notificationCenter.notifications(named: UIApplication.protectedDataDidBecomeAvailableNotification)

        guard !isProtectedDataAvailable() else {
            return
        }

        log.info("Protected data unavailable, deferring start until the device is unlocked")
        for await _ in unlocks {
            break
        }
        log.info("Protected data available, resuming start")
    }
}
