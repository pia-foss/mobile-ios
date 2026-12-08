//
//  QuickSettingsTile.swift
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

    /// Shortcuts that switch the kill switch and Automation, and open the private browser.
    public enum QuickSettingsTile {

        public struct Settings: Equatable, Sendable {
            public var isKillSwitchEnabled: Bool
            public var isAutomationEnabled: Bool

            public init(isKillSwitchEnabled: Bool = false, isAutomationEnabled: Bool = false) {
                self.isKillSwitchEnabled = isKillSwitchEnabled
                self.isAutomationEnabled = isAutomationEnabled
            }
        }

        /// Automation runs on the kill switch's on-demand rules, so a tap that would separate them asks first.
        public enum Alert: Equatable, Sendable {
            /// Turning the kill switch off also turns Automation off.
            case disableKillSwitch
            /// Turning Automation on also turns the kill switch on.
            case automationRequiresKillSwitch
        }

        public struct State: Equatable {
            public var settings: Settings
            public var alert: Alert?

            public init(settings: Settings = Settings(), alert: Alert? = nil) {
                self.settings = settings
                self.alert = alert
            }

            public var isAlertPresented: Bool { alert != nil }
        }

        public enum Action: Equatable, Sendable {
            case onAppear
            case settingsChanged(Settings)
            case killSwitchTapped
            case automationTapped
            case browserTapped
            /// Carries the alert because SwiftUI may report the dismissal before the button's action.
            case alertConfirmed(Alert)
            case alertDismissed
        }

        /// Lets the host name what was switched, as the shortcuts are icon-only.
        public enum Output: Equatable, Sendable {
            case killSwitchChanged(isEnabled: Bool)
            case automationChanged(isEnabled: Bool)
        }

        public struct Dependencies: Sendable {
            public var currentSettings: @MainActor () -> Settings
            /// Fires whenever the settings may have changed.
            public var settingsUpdates: @MainActor () -> AsyncStream<Void>
            public var saveSettings: @MainActor (Settings) -> Void
            public var openBrowser: @MainActor () -> Void
            public var emit: @MainActor (Output) -> Void

            public init(
                currentSettings: @MainActor @escaping () -> Settings,
                settingsUpdates: @MainActor @escaping () -> AsyncStream<Void>,
                saveSettings: @MainActor @escaping (Settings) -> Void,
                openBrowser: @MainActor @escaping () -> Void,
                emit: @MainActor @escaping (Output) -> Void
            ) {
                self.currentSettings = currentSettings
                self.settingsUpdates = settingsUpdates
                self.saveSettings = saveSettings
                self.openBrowser = openBrowser
                self.emit = emit
            }
        }
    }
#endif
