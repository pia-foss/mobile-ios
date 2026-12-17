//
//  GetDedicatedIpUseCaseTests.swift
//  PIA VPN-tvOSTests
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

import PIADedicatedIP
import PIALibrary
import Testing

@Suite("GetDedicatedIpUseCase")
struct GetDedicatedIpUseCaseTests {
    private let serverProvider = ServerProviderStub()
    private let sut: GetDedicatedIpUseCase

    init() {
        sut = GetDedicatedIpUseCase(serverProvider: serverProvider)
    }

    @Test("Returns the server of the stored token")
    func returnsTheServerOfTheStoredToken() {
        serverProvider.currentServers = [makeServer("regular"), makeServer("dip", dipToken: "token")]
        serverProvider.dipTokens = ["token"]

        let server = sut()

        #expect(server?.identifier == "dip")
        #expect(server?.dipToken == "token")
    }

    @Test("Returns nil when no token is stored")
    func returnsNilWithoutAToken() {
        serverProvider.currentServers = [makeServer("dip", dipToken: "token")]
        serverProvider.dipTokens = nil

        #expect(sut() == nil)
    }

    @Test("Returns nil when no server carries the stored token")
    func returnsNilWhenNoServerCarriesTheToken() {
        serverProvider.currentServers = [makeServer("regular"), makeServer("dip", dipToken: "other-token")]
        serverProvider.dipTokens = ["token"]

        #expect(sut() == nil)
    }

    @Test("isDedicatedIp matches the Dedicated IP server")
    func isDedicatedIpMatchesTheDedicatedIpServer() {
        let dipServer = makeServer("dip", dipToken: "token")
        serverProvider.currentServers = [dipServer]
        serverProvider.dipTokens = ["token"]

        #expect(sut.isDedicatedIp(dipServer))
    }

    @Test("isDedicatedIp rejects the regular server of the same region")
    func isDedicatedIpRejectsTheRegularServer() {
        serverProvider.currentServers = [makeServer("dip", dipToken: "token")]
        serverProvider.dipTokens = ["token"]

        #expect(!sut.isDedicatedIp(makeServer("dip")))
    }

    @Test("isDedicatedIp is false without a Dedicated IP")
    func isDedicatedIpIsFalseWithoutADedicatedIp() {
        let otherDipServer = makeServer("dip", dipToken: "token")
        serverProvider.currentServers = [otherDipServer]
        serverProvider.dipTokens = nil

        #expect(!sut.isDedicatedIp(otherDipServer))
    }

    private func makeServer(_ identifier: String, dipToken: String? = nil) -> Server {
        Server(
            serial: "",
            name: identifier,
            country: "us",
            hostname: "\(identifier).invalid",
            pingAddress: nil,
            dipToken: dipToken,
            regionIdentifier: identifier
        )
    }
}
