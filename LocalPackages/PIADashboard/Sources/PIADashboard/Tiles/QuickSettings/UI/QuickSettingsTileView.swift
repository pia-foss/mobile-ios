//
//  QuickSettingsTileView.swift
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
    import PIAAccessibility
    import PIAAssetsMobile
    import PIADesignSystem
    import PIALocalizations
    import SwiftUI

    /// The kill switch, Automation and private browser shortcuts, side by side under the tile's title.
    public struct QuickSettingsTileView: View {
        @StateObject private var store: QuickSettingsTileStore

        private enum Metrics {
            /// Every icon is drawn this tall, whatever its asset's size.
            static let iconHeight: CGFloat = 28
        }

        public init(dependencies: QuickSettingsTile.Dependencies) {
            self.init(
                initialState: QuickSettingsTile.State(settings: dependencies.currentSettings()),
                dependencies: dependencies
            )
        }

        init(initialState: QuickSettingsTile.State, dependencies: QuickSettingsTile.Dependencies) {
            _store = StateObject(wrappedValue: QuickSettingsTileStore(initialState: initialState, dependencies: dependencies))
        }

        public var body: some View {
            let settings = store.state.settings
            TileLayout(title: L10n.Tiles.Quicksettings.title, position: .centered) {
                // The first icon on the tile's leading edge and the last on its trailing edge, like the
                // flags in Quick Connect and Favorite Servers.
                HStack(spacing: 0) {
                    shortcut(
                        alignment: .leading,
                        icon: settings.isKillSwitchEnabled ? Asset.Piax.Global.killswitchActive : Asset.Piax.Global.killswitchInactive,
                        label: toggleLabel(L10n.Settings.ApplicationSettings.KillSwitch.title, isEnabled: settings.isKillSwitchEnabled),
                        identifier: A11y.Tiles.quickSettingsKillSwitch,
                        action: .killSwitchTapped
                    )
                    shortcut(
                        alignment: .center,
                        icon: settings.isAutomationEnabled ? Asset.Piax.Global.nmtActive : Asset.Piax.Global.nmtInactive,
                        label: toggleLabel(L10n.Tiles.Quicksetting.Automation.title, isEnabled: settings.isAutomationEnabled),
                        identifier: A11y.Tiles.quickSettingsAutomation,
                        action: .automationTapped
                    )
                    shortcut(
                        alignment: .trailing,
                        icon: Asset.Piax.Global.browserInactive,
                        label: L10n.Tiles.Quicksetting.Private.Browser.title,
                        identifier: A11y.Tiles.quickSettingsBrowser,
                        action: .browserTapped
                    )
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11y.Tiles.quickSettings)
            .onAppear { store.send(.onAppear) }
            .alert(
                alertTitle,
                isPresented: store.binding(\.isAlertPresented) { _ in .alertDismissed },
                presenting: store.state.alert,
                actions: alertActions,
                message: alertMessage
            )
        }

        private func shortcut(
            alignment: HorizontalAlignment,
            icon: ImageAsset,
            label: String,
            identifier: String,
            action: QuickSettingsTile.Action
        ) -> some View {
            Button {
                store.send(action)
            } label: {
                Image(decorative: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(height: Metrics.iconHeight)
                    // The whole space below the title is the button, with its icon in the middle.
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityIdentifier(identifier)
        }

        /// Names what a tap does, e.g. "Disable VPN Kill Switch".
        private func toggleLabel(_ title: String, isEnabled: Bool) -> String {
            "\(isEnabled ? L10n.Global.disable : L10n.Global.enable) \(title)"
        }

        private var alertTitle: String {
            switch store.state.alert {
            case .disableKillSwitch, nil: L10n.Settings.ApplicationSettings.KillSwitch.title
            case .automationRequiresKillSwitch: L10n.Tiles.Quicksetting.Automation.title
            }
        }

        @ViewBuilder
        private func alertActions(_ alert: QuickSettingsTile.Alert) -> some View {
            switch alert {
            case .disableKillSwitch:
                Button(L10n.Global.disable, role: .destructive) { store.send(.alertConfirmed(alert)) }
                Button(L10n.Global.cancel, role: .cancel) {}
            case .automationRequiresKillSwitch:
                Button(L10n.Global.enable) { store.send(.alertConfirmed(alert)) }
                    .keyboardShortcut(.defaultAction)
                Button(L10n.Global.close, role: .cancel) {}
            }
        }

        private func alertMessage(_ alert: QuickSettingsTile.Alert) -> Text {
            switch alert {
            case .disableKillSwitch: Text(L10n.Settings.Nmt.Killswitch.Disable.confirmation)
            case .automationRequiresKillSwitch: Text(L10n.Settings.Nmt.Killswitch.disabled)
            }
        }
    }

    #if DEBUG
        extension QuickSettingsTile.Dependencies {
            static func preview(_ settings: QuickSettingsTile.Settings) -> Self {
                Self(
                    currentSettings: { settings },
                    settingsUpdates: { AsyncStream { _ in } },
                    saveSettings: { _ in },
                    openBrowser: {},
                    emit: { _ in }
                )
            }
        }

        private struct QuickSettingsTilePreview: View {
            var body: some View {
                VStack(spacing: 1) {
                    TileContainer(tile: .quickSettings) {
                        QuickSettingsTileView(dependencies: .preview(QuickSettingsTile.Settings()))
                    }
                    TileContainer(tile: .quickSettings) {
                        QuickSettingsTileView(dependencies: .preview(QuickSettingsTile.Settings(isKillSwitchEnabled: true)))
                    }
                    TileContainer(tile: .quickSettings) {
                        QuickSettingsTileView(
                            dependencies: .preview(QuickSettingsTile.Settings(isKillSwitchEnabled: true, isAutomationEnabled: true))
                        )
                    }
                    TileContainer(tile: .quickSettings, status: .edit) {
                        QuickSettingsTileView(dependencies: .preview(QuickSettingsTile.Settings()))
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color.pia.outline)
            }
        }

        #Preview("Light") {
            QuickSettingsTilePreview()
        }

        #Preview("Dark") {
            QuickSettingsTilePreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
