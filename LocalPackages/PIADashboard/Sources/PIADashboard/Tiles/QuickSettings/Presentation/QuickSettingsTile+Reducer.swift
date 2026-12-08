//
//  QuickSettingsTile+Reducer.swift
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
    import CoreArchitecture

    extension QuickSettingsTile {

        enum EffectID: Hashable {
            case settingsUpdates
        }

        struct Reducer: Sendable {
            let dependencies: Dependencies

            func reduce(_ state: inout State, _ action: Action) -> Effect<Action>? {
                switch action {
                case .onAppear:
                    // Re-appearing restarts the stream under the same id rather than adding a second one.
                    return observeSettings

                case .settingsChanged(let settings):
                    state.settings = settings
                    return nil

                case .killSwitchTapped:
                    if state.settings.isKillSwitchEnabled, state.settings.isAutomationEnabled {
                        state.alert = .disableKillSwitch
                        return nil
                    }
                    state.settings.isKillSwitchEnabled.toggle()
                    return save(state.settings, output: .killSwitchChanged(isEnabled: state.settings.isKillSwitchEnabled))

                case .automationTapped:
                    if !state.settings.isAutomationEnabled, !state.settings.isKillSwitchEnabled {
                        state.alert = .automationRequiresKillSwitch
                        return nil
                    }
                    state.settings.isAutomationEnabled.toggle()
                    return save(state.settings, output: .automationChanged(isEnabled: state.settings.isAutomationEnabled))

                case .browserTapped:
                    return .fireAndForget { [dependencies] in dependencies.openBrowser() }

                case .alertConfirmed(let alert):
                    state.alert = nil
                    let isEnabled = alert == .automationRequiresKillSwitch
                    state.settings = Settings(isKillSwitchEnabled: isEnabled, isAutomationEnabled: isEnabled)
                    return save(state.settings, output: nil)

                case .alertDismissed:
                    state.alert = nil
                    return nil
                }
            }

            private func save(_ settings: Settings, output: Output?) -> Effect<Action> {
                .fireAndForget { [dependencies] in
                    dependencies.saveSettings(settings)
                    if let output {
                        dependencies.emit(output)
                    }
                }
            }

            private var observeSettings: Effect<Action> {
                .stream(id: EffectID.settingsUpdates) { [dependencies] send in
                    send(.settingsChanged(dependencies.currentSettings()))
                    for await _ in dependencies.settingsUpdates() {
                        send(.settingsChanged(dependencies.currentSettings()))
                    }
                }
            }
        }
    }
#endif
