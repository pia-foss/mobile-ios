//
//  TileAccessoriesTests.swift
//  PIADashboardTests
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
    import PIALibrary
    import PIALocalizations
    import Testing

    @testable import PIADashboard

    struct TileAccessoriesTests {
        @Test("Normal mode shows no accessories and leaves the content full width")
        func normalMode() {
            let sut = TileAccessories(tile: .ip, status: .normal, isVisible: true, showsDisclosure: false)

            #expect(!sut.showsVisibilityButton)
            #expect(sut.trailingAccessory == .none)
            #expect(sut.leadingInset == 0)
            #expect(sut.trailingInset == 0)
        }

        @Test("Normal mode shows the chevron for a tile that opens a screen")
        func normalModeWithDisclosure() {
            let sut = TileAccessories(tile: .region, status: .normal, isVisible: true, showsDisclosure: true)

            #expect(!sut.showsVisibilityButton)
            #expect(sut.trailingAccessory == .disclosure)
            #expect(sut.leadingInset == 0)
            #expect(sut.trailingInset == 27)
        }

        @Test(
            "Edit mode shows the show/hide button and leaves the trailing edge to the reorder control",
            arguments: [false, true]
        )
        func editMode(showsDisclosure: Bool) {
            let sut = TileAccessories(tile: .region, status: .edit, isVisible: true, showsDisclosure: showsDisclosure)

            #expect(sut.showsVisibilityButton)
            #expect(sut.trailingAccessory == .none)
            #expect(sut.leadingInset == 34)
            #expect(sut.trailingInset == 0)
        }

        @Test("A visible tile offers to be removed, a hidden one to be added")
        func visibilityButton() {
            let visible = TileAccessories(tile: .usage, status: .edit, isVisible: true, showsDisclosure: false)
            let hidden = TileAccessories(tile: .usage, status: .edit, isVisible: false, showsDisclosure: false)

            #expect(visible.visibilityIcon == .visible)
            #expect(visible.visibilityLabel == L10n.Tiles.Accessibility.Visible.Tile.action)
            #expect(hidden.visibilityIcon == .hidden)
            #expect(hidden.visibilityLabel == L10n.Tiles.Accessibility.Invisible.Tile.action)
        }

        @Test(
            "Fixed tiles never show accessories",
            arguments: AvailableTiles.fixedTiles(), [TileStatus.normal, .edit]
        )
        func fixedTiles(tile: AvailableTiles, status: TileStatus) {
            let sut = TileAccessories(tile: tile, status: status, isVisible: true, showsDisclosure: true)

            #expect(!sut.showsVisibilityButton)
            #expect(sut.trailingAccessory == .none)
            #expect(sut.leadingInset == 0)
            #expect(sut.trailingInset == 0)
        }
    }
#endif
