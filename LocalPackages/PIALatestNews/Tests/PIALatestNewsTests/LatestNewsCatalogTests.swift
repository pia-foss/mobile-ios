//
//  LatestNewsCatalogTests.swift
//  PIALatestNewsTests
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

import Testing

@testable import PIALatestNews

struct LatestNewsCatalogTests {

    @Test("A version that introduced news shows its cards")
    func versionWithNews() {
        #expect(LatestNews.Card.cards(forVersion: "3.7.1").map(\.id) == [.wireGuard])
    }

    @Test("A version without news shows nothing", arguments: ["1.7.1", nil] as [String?])
    func versionWithoutNews(version: String?) {
        #expect(LatestNews.Card.cards(forVersion: version).isEmpty)
    }
}
