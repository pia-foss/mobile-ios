//
//  SingleDNSMigrationTests.swift
//  PIA VPNTests
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import PIALibrary
import Testing

@testable import PIA_VPN

@Suite struct SingleDNSMigrationTests {
    private static let openVPN = KapePlatformSDKVPNType.openVPN.rawValue
    private static let wireGuard = KapePlatformSDKVPNType.wireGuard.rawValue
    private static let automatic = KapePlatformSDKVPNType.automatic.rawValue

    private let a = ["1.1.1.1", "9.9.9.9"]
    private let b = ["8.8.8.8"]

    private func merge(
        _ selected: SingleDNSMigration.Choice,
        saved: SingleDNSMigration.Choice? = nil,
        vpnType: String
    ) -> (servers: [String], customEntry: [String]) {
        SingleDNSMigration.merge(selected: selected, saved: saved ?? selected, vpnType: vpnType)
    }

    @Test func `the protocol in use keeps its DNS`() {
        let choice = SingleDNSMigration.Choice(openVPN: a, wireGuard: b)
        #expect(merge(choice, vpnType: Self.openVPN) == (a, a))
        #expect(merge(choice, vpnType: Self.wireGuard) == (b, b))
    }

    @Test func `PIA DNS on the protocol in use wins over a custom DNS on the other`() {
        let result = merge(.init(openVPN: [], wireGuard: a), vpnType: Self.openVPN)
        #expect(result.servers.isEmpty)
        #expect(result.customEntry == a)
    }

    @Test func `Automatic keeps the only custom DNS`() {
        #expect(merge(.init(openVPN: a, wireGuard: []), vpnType: Self.automatic) == (a, a))
        #expect(merge(.init(openVPN: [], wireGuard: a), vpnType: Self.automatic) == (a, a))
    }

    @Test func `Automatic prefers WireGuard's DNS when both are custom`() {
        #expect(merge(.init(openVPN: a, wireGuard: b), vpnType: Self.automatic) == (b, b))
    }

    @Test func `a custom DNS that isn't selected stays in the list`() {
        let result = merge(.init(openVPN: [], wireGuard: []), saved: .init(openVPN: a, wireGuard: b), vpnType: Self.openVPN)
        #expect(result.servers.isEmpty)
        #expect(result.customEntry == a)
    }

    @Test(arguments: [openVPN, wireGuard, automatic])
    func `PIA DNS everywhere stays PIA DNS`(vpnType: String) {
        #expect(merge(.init(openVPN: [], wireGuard: []), vpnType: vpnType) == ([], []))
    }
}
