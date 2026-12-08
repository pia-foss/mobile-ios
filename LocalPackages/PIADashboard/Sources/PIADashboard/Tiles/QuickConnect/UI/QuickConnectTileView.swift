//
//  QuickConnectTileView.swift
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
    import PIADesignSystem
    import PIALibrary
    import PIALocalizations
    import SwiftUI

    /// Up to six servers, the recent ones first, each as its flag over its country, with a heart on the
    /// favorites. Empty slots show a placeholder.
    public struct QuickConnectTileView: View {
        @StateObject private var store: QuickConnectTileStore

        private enum Metrics {
            static let horizontalPadding: CGFloat = 25
            static let verticalPadding: CGFloat = 15
        }

        public init(dependencies: QuickConnectTile.Dependencies) {
            // Inside the autoclosure, so the Keychain is only read when the store is first made, not on
            // every redraw of the dashboard.
            _store = StateObject(
                wrappedValue: QuickConnectTileStore(
                    initialState: QuickConnectTile.State(entries: dependencies.currentEntries()),
                    dependencies: dependencies
                )
            )
        }

        init(initialState: QuickConnectTile.State, dependencies: QuickConnectTile.Dependencies) {
            _store = StateObject(wrappedValue: QuickConnectTileStore(initialState: initialState, dependencies: dependencies))
        }

        public var body: some View {
            let entries = store.state.entries
            VStack(alignment: .leading, spacing: ServerSlot.Metrics.titleSpacing) {
                Text(L10n.Tiles.Quick.Connect.title.uppercased())
                    .typography(.caption1, color: .pia.onSurfaceContainerSecondary)

                HStack(alignment: .top, spacing: ServerSlot.Metrics.slotSpacing) {
                    ForEach(0..<QuickConnectTile.maxServers, id: \.self) { index in
                        slot(index < entries.count ? entries[index] : nil)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.verticalPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11y.Tiles.quickConnect)
            .onAppear { store.send(.onAppear) }
        }

        private func slot(_ entry: QuickConnectTile.Entry?) -> ServerSlot {
            guard let entry else { return ServerSlot(nil) }
            let model = ServerSlot.Model(
                name: entry.name,
                country: entry.country,
                isOffline: entry.isOffline,
                isDedicated: entry.isDedicated,
                isFavorite: entry.isFavorite
            )
            return ServerSlot(model) { store.send(.serverTapped(entry)) }
        }
    }

    #if DEBUG
        extension QuickConnectTile.Dependencies {
            static func preview(_ entries: [QuickConnectTile.Entry]) -> Self {
                Self(currentEntries: { entries }, entriesUpdates: { AsyncStream { _ in } }, emit: { _ in })
            }
        }

        private struct QuickConnectTilePreview: View {
            private static func entry(
                _ name: String,
                _ country: String,
                dipToken: String? = nil,
                offline: Bool = false,
                favorite: Bool = false
            ) -> QuickConnectTile.Entry {
                let server = Server(
                    serial: "",
                    name: name,
                    country: country,
                    hostname: "\(name.lowercased()).example.com",
                    pingAddress: nil,
                    offline: offline,
                    dipToken: dipToken,
                    regionIdentifier: name
                )
                return QuickConnectTile.Entry(server, isFavorite: favorite)
            }

            private let some = [
                entry("Germany", "DE", favorite: true),
                entry("US East", "US", dipToken: "token"),
                entry("Japan", "JP", offline: true)
            ]

            private let full = [
                entry("Germany", "DE", favorite: true),
                entry("US East", "US", dipToken: "token", favorite: true),
                entry("Japan", "JP", offline: true),
                entry("France", "FR"),
                entry("Italy", "IT"),
                entry("Spain", "ES")
            ]

            var body: some View {
                VStack(spacing: 1) {
                    TileContainer(tile: .quickConnect) {
                        QuickConnectTileView(dependencies: .preview([]))
                    }
                    TileContainer(tile: .quickConnect) {
                        QuickConnectTileView(dependencies: .preview(some))
                    }
                    TileContainer(tile: .quickConnect) {
                        QuickConnectTileView(dependencies: .preview(full))
                    }
                    TileContainer(tile: .quickConnect, status: .edit) {
                        QuickConnectTileView(dependencies: .preview(full))
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color.pia.outline)
            }
        }

        #Preview("Light") {
            QuickConnectTilePreview()
        }

        #Preview("Dark") {
            QuickConnectTilePreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
