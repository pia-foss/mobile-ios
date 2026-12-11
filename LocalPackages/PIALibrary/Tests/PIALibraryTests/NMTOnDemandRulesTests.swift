//
//  NMTOnDemandRulesTests.swift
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

import NetworkExtension
import XCTest

@testable import PIALibrary

/// Locks the Automation rules each platform installs. macOS has no cellular interface type and
/// turns a cellular rule into one matching every network, so Macs get an Ethernet rule instead.
final class NMTOnDemandRulesTests: XCTestCase {

    private var originalGenericRules: [String: Int] = [:]
    private var originalRulesEnabled = false

    override func setUp() {
        super.setUp()
        Client.database = Client.Database(group: "group.com.privateinternetaccess")
        originalGenericRules = Client.preferences.nmtGenericRules
        originalRulesEnabled = Client.preferences.nmtRulesEnabled
    }

    override func tearDown() {
        let preferences = Client.preferences.editable()
        preferences.nmtGenericRules = originalGenericRules
        preferences.nmtRulesEnabled = originalRulesEnabled
        preferences.commit()
        super.tearDown()
    }

    func testMacGetsAnEthernetRuleInsteadOfACellularOne() {
        applyGenericRules(ethernet: .alwaysDisconnect)

        let rules = installRules(isMac: true)

        XCTAssertEqual(rules.map(\.interfaceTypeMatch), [.wiFi, .ethernetOnMac])
        XCTAssertTrue(rules.last is NEOnDemandRuleDisconnect)
        XCTAssertFalse(
            rules.contains { $0.interfaceTypeMatch == .any },
            "no Mac rule may match every network")
    }

    func testMacWithoutAStoredEthernetRuleConnectsOnEthernet() {
        applyGenericRules(ethernet: nil)

        let rules = installRules(isMac: true)

        XCTAssertEqual(rules.last?.interfaceTypeMatch, .ethernetOnMac)
        XCTAssertTrue(rules.last is NEOnDemandRuleConnect)
    }

    func testIPhoneKeepsTheCellularRuleAndNoEthernetOne() {
        applyGenericRules(ethernet: .alwaysDisconnect)

        let rules = installRules(isMac: false)

        XCTAssertEqual(rules.map(\.interfaceTypeMatch), [.wiFi, .cellular])
    }

    func testTheEthernetInterfaceTypeIsTheMacOSRawValue() {
        XCTAssertEqual(NEOnDemandRuleInterfaceType.ethernetOnMac.rawValue, 1)
    }

    // MARK: - Helpers

    private func applyGenericRules(ethernet: NMTRules?) {
        let preferences = Client.preferences.editable()
        preferences.nmtRulesEnabled = true
        preferences.nmtTemporaryOpenNetworks = []
        preferences.nmtTrustedNetworkRules = [:]
        preferences.nmtGenericRules = [
            NMTType.protectedWiFi.rawValue: NMTRules.alwaysConnect.rawValue,
            NMTType.openWiFi.rawValue: NMTRules.alwaysConnect.rawValue,
            NMTType.cellular.rawValue: NMTRules.alwaysConnect.rawValue
        ]
        preferences.nmtGenericRules[NMTType.ethernet.rawValue] = ethernet?.rawValue
        preferences.commit()
    }

    private func installRules(isMac: Bool) -> [NEOnDemandRule] {
        let profile = KapePlatformSDKTunnelProfile(
            bundleIdentifier: "com.privateinternetaccess.ios.PIA-VPN.PlatformSDK-Tunnel")
        let vpn = NETunnelProviderManager()
        vpn.isOnDemandEnabled = true

        profile.applyOnDemandRules(to: vpn, force: true, configuration: makeConfiguration(), isMac: isMac)

        return vpn.onDemandRules ?? []
    }

    private func makeConfiguration() -> VPNConfiguration {
        VPNConfiguration(
            name: "PIA",
            username: "USER",
            passwordReference: Data(),
            server: Server(
                serial: "serial-1",
                name: "Server 1",
                country: "us",
                hostname: "server1.example.com",
                pingAddress: nil,
                regionIdentifier: "region-1"
            ),
            isOnDemand: true,
            disconnectsOnSleep: false
        )
    }
}
