//
//  TileAccessories.swift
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
    import CoreGraphics
    import PIALibrary
    import PIALocalizations

    /// What `TileContainer` draws around a tile: the show/hide button in edit mode, the disclosure
    /// chevron in normal mode, and how far the content is inset to make room. In edit mode the list
    /// draws its own reorder control beside the tile.
    ///
    /// A plain value so the rules can be tested without rendering a view.
    struct TileAccessories: Equatable {
        enum Metrics {
            /// The show/hide button's tap target, and the content's leading inset in edit mode.
            static let visibilityButtonSize: CGFloat = 34
            /// The disclosure chevron.
            static let accessorySize: CGFloat = 12
            /// The gap between the trailing accessory and the tile's trailing edge.
            static let accessoryTrailingPadding: CGFloat = 15
        }

        enum TrailingAccessory: Equatable {
            case none
            case disclosure
        }

        enum VisibilityIcon: Equatable {
            case visible
            case hidden
        }

        let showsVisibilityButton: Bool
        let visibilityIcon: VisibilityIcon
        let visibilityLabel: String
        let trailingAccessory: TrailingAccessory
        let leadingInset: CGFloat
        let trailingInset: CGFloat

        init(tile: AvailableTiles, status: TileStatus, isVisible: Bool, showsDisclosure: Bool) {
            let isFixed = AvailableTiles.fixedTiles().contains(tile)
            let isEditing = status == .edit && !isFixed

            showsVisibilityButton = isEditing
            visibilityIcon = isVisible ? .visible : .hidden
            visibilityLabel =
                isVisible
                ? L10n.Tiles.Accessibility.Visible.Tile.action
                : L10n.Tiles.Accessibility.Invisible.Tile.action

            if isEditing {
                trailingAccessory = .none
                leadingInset = Metrics.visibilityButtonSize
                trailingInset = 0
            } else if showsDisclosure, !isFixed {
                trailingAccessory = .disclosure
                leadingInset = 0
                trailingInset = Metrics.accessorySize + Metrics.accessoryTrailingPadding
            } else {
                trailingAccessory = .none
                leadingInset = 0
                trailingInset = 0
            }
        }
    }
#endif
