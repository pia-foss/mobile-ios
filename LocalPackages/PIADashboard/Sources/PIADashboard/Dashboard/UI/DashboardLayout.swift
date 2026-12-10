//
//  DashboardLayout.swift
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

    extension Dashboard {

        /// Where the connect button goes: above the tiles, or beside them when the screen
        /// is short (iPhone landscape) or folded like a book (one page each). Editing hides it either way.
        enum Layout: Equatable {
            /// The connect button above the tiles.
            case stacked(headerHeight: CGFloat)
            /// The connect button after the tiles, in the layout direction. Folded, the tiles take the first page and
            /// the button the second.
            case sideBySide(headerWidth: CGFloat, isFolded: Bool)

            /// The header: 250 pt tall above the tiles, or wide beside them.
            static let headerSize: CGFloat = 250
            /// The gap between the tiles and the connect button beside them.
            static let headerSpacing: CGFloat = 5
            /// Below this usable height the stacked header gives the difference to the tiles…
            static let comfortableHeight: CGFloat = 680
            /// …down to this, which still fits the 150 pt connect button.
            static let minimumHeaderHeight: CGFloat = 180
            /// A page beside the fold narrower than this can't hold the tiles or the button.
            static let minimumPageWidth: CGFloat = 320

            /// A division region of the display, in the dashboard's coordinates, as SwiftUI reports it.
            struct Division: Equatable {
                var frame: CGRect
                var isActive: Bool
            }

            /// The header's height when it's above the tiles.
            var stackedHeaderHeight: CGFloat? {
                if case .stacked(let headerHeight) = self { headerHeight } else { nil }
            }

            var isFolded: Bool {
                if case .sideBySide(_, isFolded: true) = self { true } else { false }
            }

            /// - Parameters:
            ///   - size: The dashboard's size inside the safe area.
            ///   - isCompactHeight: The vertical size class is compact, as on an iPhone in landscape.
            ///   - fold: The book fold, from `bookFold(in:width:)`.
            init(size: CGSize, isCompactHeight: Bool, fold: CGRect?) {
                if let fold {
                    // The tiles end at the fold; the button starts past the gap.
                    self = .sideBySide(headerWidth: max(0, size.width - fold.minX - Self.headerSpacing), isFolded: true)
                } else if isCompactHeight {
                    self = .sideBySide(headerWidth: Self.headerSize, isFolded: false)
                } else {
                    let shortfall = max(0, Self.comfortableHeight - size.height)
                    self = .stacked(headerHeight: max(Self.minimumHeaderHeight, Self.headerSize - shortfall))
                }
            }

            /// The fold splitting the display into two pages, as it is picked:
            /// a vertical division, preferably one that leaves two usable pages, and the active one first. An inactive
            /// fold counts too, so the layout is the same half open and fully open.
            static func bookFold(in divisions: [Division], width: CGFloat) -> CGRect? {
                let folds = divisions.filter { $0.frame.height > $0.frame.width }
                let twoPage = folds.filter {
                    $0.frame.minX >= minimumPageWidth && width - $0.frame.maxX >= minimumPageWidth
                }
                return
                    (twoPage.first(where: \.isActive) ?? twoPage.first
                    ?? folds.first(where: \.isActive) ?? folds.first)?.frame
            }
        }
    }
#endif
