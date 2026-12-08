//
//  QuickSettingsTile+Live.swift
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
    import UIKit

    extension QuickSettingsTile.Dependencies {

        @MainActor
        public static func live(emit: @MainActor @escaping (QuickSettingsTile.Output) -> Void) -> Self {
            Self(
                currentSettings: {
                    QuickSettingsTile.Settings(
                        isKillSwitchEnabled: Client.preferences.isPersistentConnection,
                        isAutomationEnabled: Client.preferences.nmtRulesEnabled
                    )
                },
                settingsUpdates: {
                    let names: [Notification.Name] = [.PIAAccountDidLogin, .PIASettingsHaveChanged, .PIAQuickSettingsHaveChanged]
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
                },
                saveSettings: { settings in
                    let preferences = Client.preferences.editable()
                    preferences.isPersistentConnection = settings.isKillSwitchEnabled
                    preferences.nmtRulesEnabled = settings.isAutomationEnabled
                    preferences.commit()
                    NotificationCenter.default.post(name: .PIAQuickSettingsHaveChanged, object: nil)
                },
                openBrowser: {
                    // The private browser if installed, else its App Store page.
                    let application = UIApplication.shared
                    let installed = [AppConstants.Browser.scheme, AppConstants.Browser.appStoreUrl]
                        .compactMap(URL.init(string:))
                        .first(where: application.canOpenURL)
                    guard let url = installed ?? URL(string: AppConstants.Browser.safariUrl) else { return }
                    application.open(url)
                },
                emit: emit
            )
        }
    }
#endif
