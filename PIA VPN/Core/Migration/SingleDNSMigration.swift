//
//  SingleDNSMigration.swift
//  PIA VPN
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

private let log = PIALogger.logger(for: SingleDNSMigration.self)

/// One-time merge of the DNS choices OpenVPN and WireGuard used to keep apart into the single one every protocol now
/// uses. The old keys are removed afterwards, so finding one means the merge still has to run.
enum SingleDNSMigration {
    private static let legacyWireGuardListKey = "Custom_Wireguard"

    struct Choice: Equatable {
        /// Empty means PIA DNS.
        var openVPN: [String]
        var wireGuard: [String]

        /// The choice of the protocol in use. Automatic can run either, so a custom DNS wins there, WireGuard's first.
        func merged(for vpnType: String) -> [String] {
            switch KapePlatformSDKVPNType(rawValue: vpnType) {
            case .openVPN: openVPN
            case .wireGuard: wireGuard
            default: wireGuard.isEmpty ? openVPN : wireGuard
            }
        }
    }

    /// - Parameters:
    ///   - selected: The DNS servers each protocol used.
    ///   - saved: The custom DNS entry each protocol had in the list, selected or not.
    /// - Returns: The servers to use, and the custom DNS entry to keep in the list.
    static func merge(selected: Choice, saved: Choice, vpnType: String) -> (servers: [String], customEntry: [String]) {
        let servers = selected.merged(for: vpnType)
        guard servers.isEmpty else { return (servers, servers) }

        let candidates = [saved.merged(for: vpnType), saved.wireGuard, saved.openVPN]
        return (servers, candidates.first { !$0.isEmpty } ?? [])
    }

    /// Must run after ``LegacyCustomDNSMigration``, which fills the old keys, and before the first tunnel-settings build.
    static func run() {
        let defaults = UserDefaults(suiteName: AppConstants.appGroup) ?? .standard
        let openVPN = defaults.stringArray(forKey: LegacyCustomDNSMigration.openVPNDnsServersKey)
        let wireGuard = defaults.stringArray(forKey: LegacyCustomDNSMigration.wireGuardDnsServersKey)
        guard openVPN != nil || wireGuard != nil else { return }

        let list = DNSList.shared
        let result = merge(
            selected: .init(openVPN: openVPN ?? [], wireGuard: wireGuard ?? []),
            saved: .init(
                openVPN: list.valueForKey(DNSList.CUSTOM_DNS_KEY),
                wireGuard: list.valueForKey(legacyWireGuardListKey)
            ),
            vpnType: Client.preferences.vpnType
        )

        let preferences = Client.preferences.editable()
        preferences.dnsServers = result.servers
        preferences.commit()

        list.removeServer(name: legacyWireGuardListKey)
        if !result.customEntry.isEmpty {
            list.addNewServerWithName(DNSList.CUSTOM_DNS_KEY, andIPs: result.customEntry)
        }
        AppPreferences.shared.usesCustomDNS = !result.servers.isEmpty

        // Last, so a crash in between runs the merge again instead of losing the choice.
        defaults.removeObject(forKey: LegacyCustomDNSMigration.openVPNDnsServersKey)
        defaults.removeObject(forKey: LegacyCustomDNSMigration.wireGuardDnsServersKey)

        log.info("Per-protocol DNS choices merged into one")
    }
}
