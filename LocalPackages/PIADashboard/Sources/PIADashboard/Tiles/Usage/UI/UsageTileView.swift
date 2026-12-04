//
//  UsageTileView.swift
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
    import PIALocalizations
    import SwiftUI

    /// The current session's downloaded and uploaded bytes, side by side.
    public struct UsageTileView: View {
        @StateObject private var store: UsageTileStore

        private enum Metrics {
            static let horizontalPadding: CGFloat = 25
            static let verticalPadding: CGFloat = 15
        }

        public init(dependencies: UsageTile.Dependencies) {
            self.init(initialState: UsageTile.State(), dependencies: dependencies)
        }

        init(initialState: UsageTile.State, dependencies: UsageTile.Dependencies) {
            _store = StateObject(wrappedValue: UsageTileStore(initialState: initialState, dependencies: dependencies))
        }

        public var body: some View {
            VStack(alignment: .leading, spacing: PIASpacing.s8) {
                Text(L10n.Tiles.Usage.title.uppercased())
                    .typography(.caption1, color: .pia.onSurfaceContainerSecondary)

                HStack(alignment: .top, spacing: 0) {
                    amount(title: L10n.Tiles.Usage.download, bytes: store.state.traffic.downloaded)
                    amount(title: L10n.Tiles.Usage.upload, bytes: store.state.traffic.uploaded)
                }
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.verticalPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11y.Tiles.usage)
            .onAppear { store.send(.onAppear) }
        }

        private func amount(title: String, bytes: UInt64) -> some View {
            VStack(alignment: .leading, spacing: PIASpacing.s4) {
                Text(title)
                    .typography(.caption2, color: .pia.onSurface)
                Text(ByteCountFormatter.string(fromByteCount: Int64(clamping: bytes), countStyle: .file))
                    .typography(.body2, color: .pia.onSurface)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    #if DEBUG
        extension UsageTile.Dependencies {
            static func preview(_ traffic: UsageTile.Traffic) -> Self {
                Self(traffic: { traffic }, trafficUpdates: { AsyncStream { _ in } })
            }
        }

        private struct UsageTilePreview: View {
            var body: some View {
                VStack(spacing: 1) {
                    TileContainer(tile: .usage) {
                        UsageTileView(dependencies: .preview(.zero))
                    }
                    TileContainer(tile: .usage) {
                        UsageTileView(dependencies: .preview(UsageTile.Traffic(downloaded: 254_312_448, uploaded: 18_874_368)))
                    }
                    TileContainer(tile: .usage, status: .edit) {
                        UsageTileView(
                            dependencies: .preview(UsageTile.Traffic(downloaded: 12_884_901_888, uploaded: 1_073_741_824))
                        )
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color.pia.outline)
            }
        }

        #Preview("Light") {
            UsageTilePreview()
        }

        #Preview("Dark") {
            UsageTilePreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
