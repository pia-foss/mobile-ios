//
//  DashboardLayoutTests.swift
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
    import CoreGraphics
    import Testing

    @testable import PIADashboard

    @Suite("Dashboard layout")
    struct DashboardLayoutTests {

        // MARK: Stacked

        @Test(
            "Above the tiles the header is 250 pt tall, giving tiles the shortfall below 680 pt, down to 180 pt",
            arguments: [
                (CGFloat(800), CGFloat(250)),
                (680, 250),
                (650, 220),
                (550, 180),
                (400, 180)
            ]
        )
        func stackedHeaderHeight(height: CGFloat, expected: CGFloat) {
            let sut = Dashboard.Layout(size: CGSize(width: 390, height: height), isCompactHeight: false, fold: nil)

            #expect(sut == .stacked(headerHeight: expected))
        }

        // MARK: Side by side

        @Test("A compact height puts the 250 pt header beside the tiles")
        func compactHeight() {
            let sut = Dashboard.Layout(size: CGSize(width: 800, height: 350), isCompactHeight: true, fold: nil)

            #expect(sut == .sideBySide(headerWidth: 250, isFolded: false))
        }

        @Test("Folded, the tiles end at the fold and the header fills the second page")
        func folded() {
            let fold = CGRect(x: 400, y: 0, width: 0, height: 700)

            let sut = Dashboard.Layout(size: CGSize(width: 800, height: 700), isCompactHeight: false, fold: fold)

            #expect(sut == .sideBySide(headerWidth: 395, isFolded: true))
        }

        // MARK: Book fold

        @Test("The fold leaving two usable pages wins over one that doesn't, active first")
        func twoPageFold() {
            let tooNarrow = Dashboard.Layout.Division(frame: CGRect(x: 200, y: 0, width: 10, height: 700), isActive: true)
            let inactive = Dashboard.Layout.Division(frame: CGRect(x: 380, y: 0, width: 0, height: 700), isActive: false)
            let active = Dashboard.Layout.Division(frame: CGRect(x: 395, y: 0, width: 10, height: 700), isActive: true)

            #expect(Dashboard.Layout.bookFold(in: [tooNarrow, inactive, active], width: 800) == active.frame)
            #expect(Dashboard.Layout.bookFold(in: [tooNarrow, inactive], width: 800) == inactive.frame)
        }

        @Test("Without a two-page fold the active fold still counts; horizontal divisions never do")
        func fallbackFold() {
            let horizontal = Dashboard.Layout.Division(frame: CGRect(x: 0, y: 300, width: 800, height: 10), isActive: true)
            let narrowInactive = Dashboard.Layout.Division(frame: CGRect(x: 100, y: 0, width: 0, height: 700), isActive: false)
            let narrowActive = Dashboard.Layout.Division(frame: CGRect(x: 200, y: 0, width: 10, height: 700), isActive: true)

            #expect(Dashboard.Layout.bookFold(in: [horizontal, narrowInactive, narrowActive], width: 800) == narrowActive.frame)
            #expect(Dashboard.Layout.bookFold(in: [horizontal], width: 800) == nil)
            #expect(Dashboard.Layout.bookFold(in: [], width: 800) == nil)
        }
    }
#endif
