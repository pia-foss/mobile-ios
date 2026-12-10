//
//  DashboardHeaderStyleTests.swift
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
    import Foundation
    import PIADesignSystem
    import PIALocalizations
    import Testing
    import UIKit

    @testable import PIADashboard

    struct DashboardHeaderStyleTests {

        @Test(
            "Each status has its own title and bar",
            arguments: [
                (Dashboard.Header.protected(elapsed: 3_723), "\(L10n.Dashboard.Vpn.protected) | 01:02:03", [UIColor.piaGreenDark20, .piaGreen]),
                (.notProtected, L10n.Dashboard.Vpn.notProtected, [.piaRedDark, .piaRed]),
                (.trustedNetwork, "\(L10n.Dashboard.Vpn.disconnected): \(L10n.Tiles.Nmt.Accessibility.trusted)", [.piaOrange, .piaOrange]),
                (.connecting, L10n.Dashboard.Vpn.connecting, []),
                (.disconnecting, L10n.Dashboard.Vpn.disconnecting, [])
            ]
        )
        func titleAndBar(header: Dashboard.Header, title: String, barColors: [UIColor]) {
            let style = Dashboard.HeaderStyle(header: header, isDark: false)

            #expect(style.title == title)
            #expect(style.barColors == barColors)
        }

        @Test("Connected, the title is grey on green and the status bar light")
        func connected() {
            let style = Dashboard.HeaderStyle(header: .protected(elapsed: 0), isDark: false)

            #expect(style.titleColor == .piaGrey6)
            #expect(style.tintColor == .piaGrey6)
            #expect(style.titleFont.pointSize == 16)
            #expect(style.statusBarStyle == .lightContent)
        }

        @Test("Disconnected, the title is white on red")
        func notProtected() {
            let style = Dashboard.HeaderStyle(header: .notProtected, isDark: false)

            #expect(style.titleColor == .white)
            #expect(style.tintColor == .white)
            #expect(style.statusBarStyle == .default)
        }

        @Test("On a trusted network the title is smaller")
        func trustedNetwork() {
            let style = Dashboard.HeaderStyle(header: .trustedNetwork, isDark: false)

            #expect(style.titleFont.pointSize == 14)
            #expect(style.titleColor == .white)
        }

        @Test(
            "Connecting and disconnecting keep the plain bar, with text that follows the appearance",
            arguments: [(false, UIColor.piaGrey6, UIStatusBarStyle.default), (true, .white, .lightContent)]
        )
        func plainBar(isDark: Bool, textColor: UIColor, statusBar: UIStatusBarStyle) {
            for header in [Dashboard.Header.connecting, .disconnecting] {
                let style = Dashboard.HeaderStyle(header: header, isDark: isDark)

                #expect(style.barColors.isEmpty)
                #expect(style.titleColor == textColor)
                #expect(style.tintColor == textColor)
                #expect(style.statusBarStyle == statusBar)
            }
        }

        @Test(
            "The time connected is shown as hours, minutes and seconds",
            arguments: [(0.0, "00:00:00"), (3_723, "01:02:03"), (90_061, "25:01:01")]
        )
        func elapsedFormat(elapsed: TimeInterval, text: String) {
            #expect(Dashboard.HeaderStyle.format(elapsed: elapsed) == text)
        }

        @Test("Without a start time the title says Protected alone")
        func protectedWithoutTime() {
            #expect(Dashboard.HeaderStyle(header: .protected(elapsed: nil), isDark: false).title == L10n.Dashboard.Vpn.protected)
        }
    }
#endif
