//
//  ConnectionTileView.swift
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

    /// The connection's protocol, port and authentication on the left, and its transport, encryption and
    /// handshake on the right, each behind its icon.
    public struct ConnectionTileView: View {
        @StateObject private var store: ConnectionTileStore

        private enum Metrics {
            static let rowSpacing: CGFloat = 10
            static let iconSpacing: CGFloat = 5
            static let iconSize: CGFloat = 20
            /// Fits "Automatic (WireGuard®)" and its longer translations in the fixed-height tile.
            static let minimumScaleFactor: CGFloat = 0.65
        }

        public init(dependencies: ConnectionTile.Dependencies) {
            self.init(
                initialState: ConnectionTile.State(details: ConnectionTile.currentDetails(dependencies)),
                dependencies: dependencies
            )
        }

        init(initialState: ConnectionTile.State, dependencies: ConnectionTile.Dependencies) {
            _store = StateObject(wrappedValue: ConnectionTileStore(initialState: initialState, dependencies: dependencies))
        }

        public var body: some View {
            let details = store.state.details
            TileLayout(title: L10n.Settings.Connection.title, position: .centered) {
                TileColumns {
                    VStack(alignment: .leading, spacing: Metrics.rowSpacing) {
                        row(icon: Asset.Piax.Tiles.ConnectionTile.iconProtocol, value: details.vpnProtocol)
                        row(icon: Asset.Piax.Tiles.ConnectionTile.iconPort, value: details.port)
                        row(icon: Asset.Piax.Tiles.ConnectionTile.iconAuthentication, value: details.authentication)
                    }
                } trailing: {
                    VStack(alignment: .leading, spacing: Metrics.rowSpacing) {
                        row(icon: Asset.Piax.Tiles.ConnectionTile.iconSocket, value: details.transport)
                        row(icon: Asset.Piax.Tiles.ConnectionTile.iconEncryption, value: details.encryption)
                        row(icon: Asset.Piax.Tiles.ConnectionTile.iconHandshake, value: details.handshake)
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11y.Tiles.connection)
            .onAppear { store.send(.onAppear) }
        }

        private func row(icon: ImageAsset, value: String) -> some View {
            HStack(spacing: Metrics.iconSpacing) {
                Image(decorative: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                Text(value)
                    .typography(.body2, color: .pia.onSurface)
                    .lineLimit(1)
                    .minimumScaleFactor(Metrics.minimumScaleFactor)
            }
        }
    }

    #if DEBUG
        extension ConnectionTile.Dependencies {
            static func preview(_ settings: ConnectionTile.Settings) -> Self {
                Self(currentSettings: { settings }, settingsUpdates: { AsyncStream { _ in } })
            }
        }

        private struct ConnectionTilePreview: View {
            private static let openVPN = ConnectionTile.OpenVPNSettings(cipher: "AES-128-GCM", auth: "SHA256")

            private let settings: [ConnectionTile.Settings] = [
                .init(vpnProtocol: .wireGuard, openVPN: openVPN),
                .init(
                    vpnProtocol: .openVPN,
                    openVPN: .init(transport: "TCP", port: 443, cipher: "AES-256-GCM", auth: "SHA256")
                ),
                .init(vpnProtocol: .automatic, openVPN: openVPN),
                .init(
                    vpnProtocol: .automatic,
                    openVPN: openVPN,
                    resolved: .init(vpnProtocol: .wireGuard, transport: "UDP", port: 1337)
                )
            ]

            var body: some View {
                VStack(spacing: 1) {
                    ForEach(settings.indices, id: \.self) { index in
                        TileContainer(tile: .connectionTile) {
                            ConnectionTileView(dependencies: .preview(settings[index]))
                        }
                    }
                    TileContainer(tile: .connectionTile, status: .edit) {
                        ConnectionTileView(dependencies: .preview(settings[1]))
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color.pia.outline)
            }
        }

        #Preview("Light") {
            ConnectionTilePreview()
        }

        #Preview("Dark") {
            ConnectionTilePreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
