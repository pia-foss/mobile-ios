//
//  DashboardHeaderStyle.swift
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
    import PIALocalizations
    import UIKit

    extension Dashboard {

        /// How the host's navigation bar shows the dashboard's status: a title
        /// over a bar coloured for the status. The navigation bar belongs to the host, so `DashboardView` hands
        /// this over rather than drawing it.
        public struct HeaderStyle: Equatable {
            public var title: String
            public var titleFont: UIFont
            public var titleColor: UIColor
            /// For the bar's buttons.
            public var tintColor: UIColor
            /// A gradient from the first colour; empty for the theme's plain bar.
            public var barColors: [UIColor]
            public var statusBarStyle: UIStatusBarStyle

            public init(header: Header, isDark: Bool) {
                let plainText: UIColor = isDark ? .white : .piaGrey6
                let titleFont = Self.font(size: 16, weight: .medium)
                // Light on the coloured bars and in dark mode, as the theme decides it.
                let defaultStatusBar: UIStatusBarStyle = isDark ? .lightContent : .default

                switch header {
                case .protected(let elapsed):
                    self.init(
                        title: elapsed.map { "\(L10n.Dashboard.Vpn.protected) | \(Self.format(elapsed: $0))" } ?? L10n.Dashboard.Vpn.protected,
                        titleFont: titleFont,
                        titleColor: .piaGrey6,
                        tintColor: .piaGrey6,
                        barColors: [.piaGreenDark20, .piaGreen],
                        statusBarStyle: .lightContent
                    )
                case .notProtected:
                    self.init(
                        title: L10n.Dashboard.Vpn.notProtected,
                        titleFont: titleFont,
                        titleColor: .white,
                        tintColor: .white,
                        barColors: [.piaRedDark, .piaRed],
                        statusBarStyle: defaultStatusBar
                    )
                case .trustedNetwork:
                    self.init(
                        title: "\(L10n.Dashboard.Vpn.disconnected): \(L10n.Tiles.Nmt.Accessibility.trusted)",
                        titleFont: Self.font(size: 14, weight: .regular),
                        titleColor: .white,
                        tintColor: .white,
                        barColors: [.piaOrange, .piaOrange],
                        statusBarStyle: defaultStatusBar
                    )
                case .connecting, .disconnecting:
                    self.init(
                        title: header == .connecting ? L10n.Dashboard.Vpn.connecting : L10n.Dashboard.Vpn.disconnecting,
                        titleFont: titleFont,
                        titleColor: plainText,
                        tintColor: plainText,
                        barColors: [],
                        statusBarStyle: defaultStatusBar
                    )
                }
            }

            init(
                title: String,
                titleFont: UIFont,
                titleColor: UIColor,
                tintColor: UIColor,
                barColors: [UIColor],
                statusBarStyle: UIStatusBarStyle
            ) {
                self.title = title
                self.titleFont = titleFont
                self.titleColor = titleColor
                self.tintColor = tintColor
                self.barColors = barColors
                self.statusBarStyle = statusBarStyle
            }

            /// The app's Roboto, which only the app registers; the system font stands in elsewhere, as in tests.
            static func font(size: CGFloat, weight: UIFont.Weight) -> UIFont {
                let roboto: UIFont? = weight == .medium ? .mediumFontWith(size: size) : .regularFontWith(size: size)
                return roboto ?? .systemFont(ofSize: size, weight: weight)
            }

            /// The time connected as hours, minutes and seconds, e.g. `01:02:03`; hours go past 24.
            static func format(elapsed: TimeInterval) -> String {
                elapsedFormatter.string(from: elapsed) ?? ""
            }

            /// Shared: the header is worked out on every redraw, every second while connected.
            private static let elapsedFormatter: DateComponentsFormatter = {
                let formatter = DateComponentsFormatter()
                formatter.unitsStyle = .positional
                formatter.allowedUnits = [.hour, .minute, .second]
                formatter.zeroFormattingBehavior = .pad
                return formatter
            }()
        }
    }
#endif
