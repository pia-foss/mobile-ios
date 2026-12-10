//
//  TileLayout.swift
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
    import PIADesignSystem
    import SwiftUI

    /// The spacing every tile shares, so their titles and content line up down the dashboard.
    enum TileMetrics {
        static let horizontalPadding: CGFloat = 25
        static let verticalPadding: CGFloat = 15
        static let titleSpacing: CGFloat = 8
        /// Between `TileColumns`' two columns; leaves room for the IP tile's arrow at the tile's middle.
        static let columnSpacing: CGFloat = 24
        /// The height of a row of flags.
        static let iconRowHeight: CGFloat = 40
    }

    /// The frame every tile draws its content in: its title on top, then the content below it, with the
    /// same padding in every tile so their titles and content line up down the dashboard.
    struct TileLayout<Content: View>: View {

        /// Where the content sits in the space below the title.
        enum ContentPosition {
            /// Right below the title.
            case top
            /// In the middle of the space below the title.
            case centered
        }

        private let title: String?
        private let position: ContentPosition
        private let content: Content

        /// - Parameters:
        ///   - title: The tile's title, shown in capitals; `nil` when the content brings its own.
        ///   - position: Where the content sits below the title.
        ///   - content: What the tile shows below its title.
        init(title: String?, position: ContentPosition = .top, @ViewBuilder content: () -> Content) {
            self.title = title
            self.position = position
            self.content = content()
        }

        var body: some View {
            VStack(alignment: .leading, spacing: TileMetrics.titleSpacing) {
                if let title {
                    TileTitle(title)
                }
                switch position {
                case .top:
                    content
                case .centered:
                    content.frame(maxHeight: .infinity)
                }
            }
            .padding(.horizontal, TileMetrics.horizontalPadding)
            .padding(.vertical, TileMetrics.verticalPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    /// A tile's title: small grey capitals.
    struct TileTitle: View {
        private let text: String

        init(_ text: String) {
            self.text = text
        }

        var body: some View {
            Text(text.uppercased())
                .typography(.caption1, color: .pia.onSurfaceContainerSecondary)
        }
    }

    /// A label over a value inside a tile, such as Usage's "Download".
    struct TileLabel: View {
        private let text: String

        init(_ text: String) {
            self.text = text
        }

        var body: some View {
            Text(text)
                .typography(.caption2, color: .pia.onSurfaceContainerSecondary)
        }
    }

    /// Two equal columns, so the second one starts at the same place in every tile that has two.
    struct TileColumns<Leading: View, Trailing: View>: View {
        private let leading: Leading
        private let trailing: Trailing

        init(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
            self.leading = leading()
            self.trailing = trailing()
        }

        var body: some View {
            HStack(alignment: .top, spacing: TileMetrics.columnSpacing) {
                leading.frame(maxWidth: .infinity, alignment: .leading)
                trailing.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
#endif
