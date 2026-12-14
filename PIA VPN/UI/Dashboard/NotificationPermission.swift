//
//  NotificationPermission.swift
//  PIA VPN
//
//  Created on 09/12/26.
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

import UIKit

/// The notification permission the dashboard asks for each time it appears while logged in; iOS only shows
/// the prompt the first time. `AppDelegate` follows up once if it's denied, pointing to Settings.
enum NotificationPermission {

    @MainActor
    static func request() {
        #if !targetEnvironment(simulator)
            // The legacy API, because `AppDelegate.application(_:didRegister:)` is what offers Settings.
            let settings = UIUserNotificationSettings(types: [.alert, .badge, .sound], categories: nil)
            UIApplication.shared.registerUserNotificationSettings(settings)
        #endif
    }
}
