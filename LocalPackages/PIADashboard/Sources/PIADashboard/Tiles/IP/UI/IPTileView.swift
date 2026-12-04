//
//  IPTileView.swift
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

    /// The public IP on the left and the VPN IP on the right, with an arrow between them.
    public struct IPTileView: View {
        @StateObject private var store: IPTileStore

        private enum Metrics {
            static let horizontalPadding: CGFloat = 25
            static let arrowSpacing: CGFloat = 10
            static let arrowSize = CGSize(width: 10, height: 20)
        }

        public init(dependencies: IPTile.Dependencies) {
            self.init(
                initialState: IPTile.State(addresses: dependencies.currentAddresses()),
                dependencies: dependencies
            )
        }

        init(initialState: IPTile.State, dependencies: IPTile.Dependencies) {
            _store = StateObject(wrappedValue: IPTileStore(initialState: initialState, dependencies: dependencies))
        }

        public var body: some View {
            HStack(spacing: 0) {
                address(title: "IP", value: store.state.addresses.publicIP, identifier: A11y.Tiles.publicIP)
                    .padding(.leading, Metrics.horizontalPadding)
                    .padding(.trailing, Metrics.arrowSpacing)

                Image(decorative: Asset.Piax.Tiles.ipTriangle)
                    .resizable()
                    .frame(width: Metrics.arrowSize.width, height: Metrics.arrowSize.height)

                address(title: "VPN IP", value: store.state.addresses.vpnIP, identifier: A11y.Tiles.vpnIP)
                    .padding(.leading, Metrics.horizontalPadding)
                    .padding(.trailing, Metrics.horizontalPadding)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11y.Tiles.ip)
            .onAppear { store.send(.onAppear) }
        }

        private func address(title: String, value: String?, identifier: String) -> some View {
            VStack(alignment: .leading, spacing: PIASpacing.s4) {
                Text(title)
                    .typography(.caption1, color: .pia.onSurfaceContainerSecondary)
                Text(value ?? "---")
                    .typography(.body2, color: .pia.onSurface)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(value ?? L10n.Global.empty)
                    .accessibilityIdentifier(identifier)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    #if DEBUG
        extension IPTile.Dependencies {
            static func preview(_ addresses: IPTile.Addresses) -> Self {
                Self(currentAddresses: { addresses }, addressUpdates: { AsyncStream { _ in } })
            }
        }

        private struct IPTilePreview: View {
            var body: some View {
                VStack(spacing: 1) {
                    TileContainer(tile: .ip) {
                        IPTileView(dependencies: .preview(IPTile.Addresses(publicIP: "203.0.113.24")))
                    }
                    TileContainer(tile: .ip) {
                        IPTileView(dependencies: .preview(IPTile.Addresses(publicIP: "203.0.113.24", vpnIP: "198.51.100.7")))
                    }
                    TileContainer(tile: .ip) {
                        IPTileView(
                            dependencies: .preview(
                                IPTile.Addresses(publicIP: "2001:db8:85a3::8a2e:370:7334", vpnIP: "2001:db8:1f70::999:de8:7648")
                            )
                        )
                    }
                    TileContainer(tile: .ip, status: .edit) {
                        IPTileView(dependencies: .preview(IPTile.Addresses()))
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color.pia.outline)
            }
        }

        #Preview("Light") {
            IPTilePreview()
        }

        #Preview("Dark") {
            IPTilePreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
