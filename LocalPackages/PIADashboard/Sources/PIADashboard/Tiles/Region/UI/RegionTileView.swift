//
//  RegionTileView.swift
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

    /// The VPN server's name over a world map with a dot where it is. Tapping it opens the region list.
    public struct RegionTileView: View {
        @StateObject private var store: RegionTileStore
        @Environment(\.colorScheme) private var colorScheme

        private enum Metrics {
            static let horizontalPadding: CGFloat = 25
            static let verticalPadding: CGFloat = 15
            static let titleSpacing: CGFloat = 4
            static let geoIconSize: CGFloat = 19
            static let geoIconSpacing: CGFloat = 5
            static let mapAspectRatio: CGFloat = 403 / 202
            /// The map is faint behind the text in light mode.
            static let lightMapOpacity: Double = 0.15
            static let dotSize: CGFloat = 4
            static let dotHaloSize: CGFloat = 8
            static let badgeSpacing: CGFloat = 10
            static let badgeHorizontalPadding: CGFloat = 10
            static let badgeVerticalPadding: CGFloat = 3
            static let badgeCornerRadius: CGFloat = 10
            static let badgeBorderWidth: CGFloat = 0.5
        }

        public init(dependencies: RegionTile.Dependencies) {
            self.init(
                initialState: RegionTile.State(connection: dependencies.currentConnection()),
                dependencies: dependencies
            )
        }

        init(initialState: RegionTile.State, dependencies: RegionTile.Dependencies) {
            _store = StateObject(wrappedValue: RegionTileStore(initialState: initialState, dependencies: dependencies))
        }

        public var body: some View {
            let connection = store.state.connection
            Button {
                store.send(.tapped)
            } label: {
                ZStack(alignment: .topLeading) {
                    map(showing: connection.server?.location)
                        .padding(.vertical, Metrics.verticalPadding)
                        .padding(.trailing, Metrics.horizontalPadding)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)

                    details(connection)
                        .padding(.horizontal, Metrics.horizontalPadding)
                        .padding(.top, Metrics.verticalPadding)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(TileButtonStyle())
            .accessibilityIdentifier(A11y.Tiles.region)
            .onAppear { store.send(.onAppear) }
        }

        private func details(_ connection: RegionTile.Connection) -> some View {
            VStack(alignment: .leading, spacing: Metrics.titleSpacing) {
                Text(L10n.Tiles.Region.title.uppercased())
                    .typography(.caption1, color: .pia.onSurfaceContainerSecondary)

                HStack(spacing: Metrics.geoIconSpacing) {
                    if connection.server?.isGeo == true {
                        Image(decorative: Asset.iconGeo)
                            .resizable()
                            .frame(width: Metrics.geoIconSize, height: Metrics.geoIconSize)
                    }
                    Text(connection.title)
                        .typography(.body2, color: .pia.onSurface)
                        .lineLimit(2)
                }

                if let dedicatedIP = connection.server?.dedicatedIP {
                    dedicatedIPRow(dedicatedIP)
                }
            }
        }

        private func dedicatedIPRow(_ ip: String) -> some View {
            HStack(spacing: Metrics.badgeSpacing) {
                Text(ip)
                    .typography(.caption1, color: .pia.onSurfaceContainerSecondary)
                Text(L10n.Dedicated.Ip.title.uppercased())
                    .typography(.caption2, color: .pia.onSurfaceContainerSecondary)
                    .padding(.horizontal, Metrics.badgeHorizontalPadding)
                    .padding(.vertical, Metrics.badgeVerticalPadding)
                    .background(
                        RoundedRectangle(cornerRadius: Metrics.badgeCornerRadius)
                            .fill(Color.pia.surfaceContainerPrimary)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Metrics.badgeCornerRadius)
                            .stroke(Color.pia.onSurfaceContainerSecondary, lineWidth: Metrics.badgeBorderWidth)
                    )
            }
        }

        private func map(showing location: RegionTile.Location?) -> some View {
            Image(decorative: Asset.Piax.DarkMap.darkMap)
                .resizable()
                .aspectRatio(Metrics.mapAspectRatio, contentMode: .fit)
                .opacity(colorScheme == .light ? Metrics.lightMapOpacity : 1)
                .overlay(
                    GeometryReader { proxy in
                        if let point = location?.point(onMapOf: proxy.size) {
                            dot.position(point)
                        }
                    }
                )
        }

        private var dot: some View {
            ZStack {
                Circle()
                    .fill(Color.pia.primary.opacity(0.2))
                    .frame(width: Metrics.dotHaloSize, height: Metrics.dotHaloSize)
                Circle()
                    .fill(Color.pia.primary)
                    .frame(width: Metrics.dotSize, height: Metrics.dotSize)
            }
        }
    }

    #if DEBUG
        extension RegionTile.Dependencies {
            static func preview(_ connection: RegionTile.Connection) -> Self {
                Self(currentConnection: { connection }, connectionUpdates: { AsyncStream { _ in } }, openRegionList: {})
            }
        }

        private struct RegionTilePreview: View {
            private static let berlin = RegionTile.Location(latitude: 52.52, longitude: 13.4)

            private let connections: [RegionTile.Connection] = [
                .init(),
                .init(automaticServerName: "Spain", status: .connected),
                .init(server: .init(name: "DE Berlin", location: berlin), status: .connected),
                .init(server: .init(name: "Bahamas", isGeo: true, location: .init(latitude: 25.03, longitude: -77.4))),
                .init(server: .init(name: "US New York", dedicatedIP: "198.51.100.7", location: .init(latitude: 40.71, longitude: -74.0))),
                .init(server: .init(name: "DE Berlin", location: berlin), status: .connecting)
            ]

            var body: some View {
                ScrollView {
                    VStack(spacing: 1) {
                        ForEach(connections.indices, id: \.self) { index in
                            TileContainer(tile: .region, showsDisclosure: true) {
                                RegionTileView(dependencies: .preview(connections[index]))
                            }
                        }
                        TileContainer(tile: .region, status: .edit) {
                            RegionTileView(dependencies: .preview(connections[2]))
                        }
                    }
                }
                .background(Color.pia.outline)
            }
        }

        #Preview("Light") {
            RegionTilePreview()
        }

        #Preview("Dark") {
            RegionTilePreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
