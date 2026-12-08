//
//  MessageTileTests.swift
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
    import SwiftUI
    import Testing

    @testable import PIADashboard

    struct MessageTileTests {

        @Test("The link takes the place of $1, in the link color")
        func linkReplacesPlaceholder() throws {
            let message = Dashboard.Message(text: "Your IP changed. $1", link: "Learn more", level: .api)

            let text = message.attributedText(linkColor: .green)

            #expect(String(text.characters) == "Your IP changed. Learn more")
            let range = try #require(text.range(of: "Learn more"))
            #expect(text[range].foregroundColor == .green)
            #expect(text[try #require(text.range(of: "Your IP"))].foregroundColor == nil)
        }

        @Test("Without a link the text is plain")
        func noLink() {
            let message = Dashboard.Message(text: "Settings updated.", level: .system)

            let text = message.attributedText(linkColor: .orange)

            #expect(String(text.characters) == "Settings updated.")
            #expect(text.runs.allSatisfy { $0.foregroundColor == nil })
        }
    }
#endif
