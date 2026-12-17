//
//  ServerAutomaticTests.swift
//  PIALibraryTests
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

import Foundation
import Testing

@testable import PIALibrary

@Suite("Server automatic flags")
struct ServerAutomaticTests {

    @Test("The placeholder server is Automatic")
    func placeholderIsAutomatic() {
        let placeholder = makeServer(hostname: "auto.bogus.domain", regionIdentifier: "auto")

        #expect(placeholder.isAutomatic)
    }

    @Test("A region is not Automatic")
    func regionIsNotAutomatic() {
        #expect(!makeServer(hostname: "de-frankfurt.example").isAutomatic)
    }

    @Test("A region eligible for automatic selection is not the Automatic placeholder")
    func autoRegionIsNotThePlaceholder() {
        let region = makeServer(hostname: "de-frankfurt.example", isAutoRegion: true)

        #expect(region.isAutoRegion)
        #expect(!region.isAutomatic)
    }

    @Test("Decoding reads the auto_region flag", arguments: [true, false, nil] as [Bool?])
    func decodingReadsAutoRegion(autoRegion: Bool?) throws {
        var region: [String: Any] = ["id": "de", "name": "Germany", "country": "DE", "dns": "de-frankfurt.example"]
        region["auto_region"] = autoRegion
        let data = try JSONSerialization.data(withJSONObject: region)

        let server = try JSONDecoder().decode(Server.self, from: data)

        #expect(server.isAutoRegion == (autoRegion ?? false))
    }

    @Test("Encoding keeps the auto_region flag")
    func encodingKeepsAutoRegion() throws {
        let region = makeServer(hostname: "de-frankfurt.example", isAutoRegion: true)

        let data = try JSONEncoder().encode(region)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let decoded = try JSONDecoder().decode(Server.self, from: data)

        #expect(json["auto_region"] as? Bool == true)
        #expect(decoded.isAutoRegion)
    }

    private func makeServer(hostname: String, regionIdentifier: String = "region", isAutoRegion: Bool = false) -> Server {
        Server(
            serial: "",
            name: "name",
            country: "de",
            hostname: hostname,
            pingAddress: nil,
            regionIdentifier: regionIdentifier,
            isAutoRegion: isAutoRegion
        )
    }
}
