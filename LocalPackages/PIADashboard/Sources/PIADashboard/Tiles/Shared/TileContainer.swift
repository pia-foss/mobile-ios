//
//  TileContainer.swift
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
    import PIAAssetsMobile
    import PIADesignSystem
    import PIALibrary
    import SwiftUI

    /// The row every dashboard tile is drawn in.
    ///
    /// It gives the tile its height, background and accessibility identifier, and in edit mode adds the
    /// show/hide button before it. The tile only draws its own content; the dashboard's list draws the
    /// reorder control. Which tiles are visible, and in what order, belongs to the dashboard: the container
    /// just reports taps on the show/hide button through `onToggleVisibility`. A tile whose button uses
    /// `TileButtonStyle` lights up while pressed.
    public struct TileContainer<Content: View>: View {
        @State private var isPressed = false
        private let tile: AvailableTiles
        private let accessories: TileAccessories
        private let status: TileStatus
        private let onToggleVisibility: () -> Void
        private let content: Content

        /// - Parameters:
        ///   - tile: The tile being drawn; sets the height and the accessibility identifier.
        ///   - status: `.edit` shows the show/hide button. Fixed tiles never show it.
        ///   - isVisible: Whether the tile is on the dashboard, which picks the show/hide button's icon and label.
        ///   - showsDisclosure: Shows a chevron in normal mode, for tiles that open a screen when tapped.
        ///   - onToggleVisibility: Called when the show/hide button is tapped.
        ///   - content: The tile itself.
        public init(
            tile: AvailableTiles,
            status: TileStatus = .normal,
            isVisible: Bool = true,
            showsDisclosure: Bool = false,
            onToggleVisibility: @escaping () -> Void = {},
            @ViewBuilder content: () -> Content
        ) {
            self.tile = tile
            self.accessories = TileAccessories(
                tile: tile,
                status: status,
                isVisible: isVisible,
                showsDisclosure: showsDisclosure
            )
            self.status = status
            self.onToggleVisibility = onToggleVisibility
            self.content = content()
        }

        public var body: some View {
            content
                // A tile without a fixed height (the promo banner) takes its content's height instead.
                .frame(maxWidth: .infinity, maxHeight: tile.height == nil ? nil : .infinity)
                .padding(.leading, accessories.leadingInset)
                .padding(.trailing, accessories.trailingInset)
                .overlay(alignment: .leading) { visibilityButton }
                .overlay(alignment: .trailing) { trailingAccessory }
                .frame(height: tile.height)
                .frame(maxWidth: .infinity)
                .background(isHighlighted ? Color.pia.surfaceContainerPrimary : Color.pia.background)
                .onPreferenceChange(TileHighlightKey.self) { isPressed = $0 }
                .animation(.easeInOut(duration: 0.3), value: status)
                .animation(.easeOut(duration: 0.1), value: isHighlighted)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(ifPresent: tile.accessibilityIdentifier)
        }

        /// Only in normal mode, where the tile's button works.
        private var isHighlighted: Bool {
            isPressed && status == .normal
        }

        @ViewBuilder
        private var visibilityButton: some View {
            if accessories.showsVisibilityButton {
                Button {
                    onToggleVisibility()
                } label: {
                    Image(asset: accessories.visibilityIcon == .visible ? Asset.Piax.Global.eyeActive : Asset.Piax.Global.eyeInactive)
                        .frame(
                            width: TileAccessories.Metrics.visibilityButtonSize,
                            height: TileAccessories.Metrics.visibilityButtonSize
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessories.visibilityLabel)
                .transition(.opacity)
            }
        }

        @ViewBuilder
        private var trailingAccessory: some View {
            switch accessories.trailingAccessory {
            case .none:
                EmptyView()
            case .disclosure:
                accessoryImage(Asset.Piax.Tiles.openTileDetails)
                    .opacity(isHighlighted ? 0 : 1)
            }
        }

        @ViewBuilder
        private func accessoryImage(_ asset: ImageAsset) -> some View {
            Image(decorative: asset)
                .resizable()
                .scaledToFit()
                .frame(width: TileAccessories.Metrics.accessorySize, height: TileAccessories.Metrics.accessorySize)
                .padding(.trailing, TileAccessories.Metrics.accessoryTrailingPadding)
                .transition(.opacity)
        }
    }

    extension View {
        /// Messages has no identifier of its own; an empty one would still show up in UI tests.
        @ViewBuilder
        fileprivate func accessibilityIdentifier(ifPresent identifier: String?) -> some View {
            if let identifier {
                accessibilityIdentifier(identifier)
            } else {
                self
            }
        }
    }

    #if DEBUG
        private struct TileContainerPreview: View {
            var body: some View {
                VStack(spacing: 1) {
                    TileContainer(tile: .ip) { label("Normal") }
                    TileContainer(tile: .region, showsDisclosure: true) { label("Normal, disclosure") }
                    TileContainer(tile: .ip, status: .edit) { label("Edit, visible") }
                    TileContainer(tile: .ip, status: .edit, isVisible: false) { label("Edit, hidden") }
                    TileContainer(tile: .feedback, status: .edit) { label("Edit, fixed tile") }
                    TileContainer(tile: .connectionTile) { label("Connection tile, 150 pt") }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color.pia.outline)
            }

            private func label(_ text: String) -> some View {
                Text(text).typography(.subtitle2, color: .pia.onSurface)
            }
        }

        #Preview("Light") {
            TileContainerPreview()
        }

        #Preview("Dark") {
            TileContainerPreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
