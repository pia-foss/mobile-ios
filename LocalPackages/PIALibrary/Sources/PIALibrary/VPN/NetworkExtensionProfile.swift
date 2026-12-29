//
//  NetworkExtensionProfile.swift
//  PIALibrary
//
//  Created by Davide De Rosa on 12/25/17.
//  Copyright © 2020 Private Internet Access, Inc.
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
import NetworkExtension

private let log = PIALogger.logger(for: NetworkExtensionProfile.self)

/// Specific protocol bridging a `VPNProfile` to a native `NEVPNProtocol` from Apple's NetworkExtension framwork.
public protocol NetworkExtensionProfile: VPNProfile {

    /// The bundle identifier of the Network Extension this profile installs and drives.
    ///
    /// Identifies the profile's own NE configuration independently of any particular
    /// `NETunnelProviderManager` object, which `loadAllFromPreferences` vends anew on every call.
    var providerBundleIdentifier: String? { get }
}

extension NetworkExtensionProfile {

    /// :nodoc:
    private var neProfile: NEVPNManager? {
        return native as? NEVPNManager
    }

    /**
     Whether `manager` drives this profile's own Network Extension configuration.

     `.NEVPNStatusDidChange` is delivered for every tunnel provider the process has loaded — a
     stale legacy configuration left behind by an upgrade keeps posting while it is torn down — so
     status handling has to tell our own events apart from theirs.

     Matched on the provider bundle identifier rather than on identity with ``native``: `find()`
     rebinds ``native`` to a fresh manager instance on every lookup, so an identity anchor is only
     valid until the next one. A lookup from an unrelated path (the dashboard polls data usage
     continuously) would otherwise move it mid-connection and every subsequent status change would
     be silently dropped, stranding the app on a stale status.
     */
    func owns(_ manager: NEVPNManager) -> Bool {
        guard let expected = providerBundleIdentifier,
            let tunnelProtocol = manager.protocolConfiguration as? NETunnelProviderProtocol,
            let actual = tunnelProtocol.providerBundleIdentifier
        else {
            return false
        }
        return actual == expected
    }

    /// :nodoc:
    public var serverAddress: String? {
        return neProfile?.protocolConfiguration?.serverAddress
    }

    /// Builds and applies the Connect-on-Demand rules for `vpn` from the user's NMT preferences.
    ///
    /// - Parameter isMac: Whether the app runs on a Mac, where the wired rule replaces the cellular one
    func applyOnDemandRules(
        to vpn: NEVPNManager,
        force: Bool,
        configuration: VPNConfiguration,
        isMac: Bool = ProcessInfo.processInfo.isMacCatalystApp
    ) {
        let trustedNetworks = Client.preferences.nmtTrustedNetworkRules

        vpn.onDemandRules = []

        guard vpn.isOnDemandEnabled else { return }

        if Client.preferences.nmtRulesEnabled {
            log.debug("Network Management Rule Enabled: \(Client.preferences.nmtRulesEnabled)")
            log.debug("Network Management Rules for Trusted Networks: \(Client.preferences.nmtTrustedNetworkRules)")
            log.debug("Network Management Generic rules: \(Client.preferences.nmtGenericRules)")
            configureOnDemandOnWiFiNetworksFor(trustedNetworks, vpn)
            if isMac {
                configureOnDemandOnEthernetNetworks(vpn)
            } else {
                configureOnDemandOnCellularNetworks(vpn)
            }
        } else {
            log.debug("Network Management Tool is not enabled")
            configureDefaultOnDemandRules(force, vpn, configuration)
        }
    }

    /**
     Waits until the connection is no longer tearing down, giving up after 5 seconds.

     NetworkExtension silently drops a start request issued while the connection is
     `.disconnecting`, and no further status change follows to trigger a retry. A
     reconnect hits that window routinely: `disconnect()` returns as soon as its
     preferences round-trip lands, well before the tunnel is actually down. The
     on-demand rules used to hide this by bringing the tunnel back up, but with the
     kill switch off — in particular on the reconnect that follows disabling it —
     nothing does, and the VPN stays down for good. The timeout keeps a wedged
     teardown from swallowing the start for good.

     - Parameter connection: The connection whose teardown must complete first.
     */
    @MainActor
    func waitForTeardown(of connection: NEVPNConnection) async {
        guard connection.status == .disconnecting else {
            return
        }

        log.debug("The tunnel is still disconnecting, waiting for it to go down before starting")

        // Subscribed before `TeardownWait` checks the status again, so a teardown that
        // completes in between is still seen.
        let (changes, continuation) = AsyncStream<Void>.makeStream()
        let observer = NotificationCenter.default.addObserver(forName: .NEVPNStatusDidChange, object: connection, queue: .main) { _ in
            continuation.yield()
        }
        defer {
            NotificationCenter.default.removeObserver(observer)
            continuation.finish()
        }

        await TeardownWait.wait(
            until: { connection.status != .disconnecting },
            changes: changes,
            timeout: 5
        )
    }

    private func configureOnDemandOnWiFiNetworksFor(
        _ trustedNetworks: [String: Int],
        _ vpn: NEVPNManager
    ) {

        let genericRules = Client.preferences.nmtGenericRules
        let rule = genericRules[NMTType.protectedWiFi.rawValue]

        vpn.onDemandRules = []

        //First, Open networks
        let openNetworks = Client.preferences.nmtTemporaryOpenNetworks
        openNetworks.forEach { network in

            switch genericRules[NMTType.openWiFi.rawValue] {
            case NMTRules.alwaysConnect.rawValue:
                let ruleConnect = NEOnDemandRuleConnect()
                ruleConnect.interfaceTypeMatch = .wiFi
                ruleConnect.ssidMatch = [network]
                vpn.onDemandRules?.append(ruleConnect)
            case NMTRules.alwaysDisconnect.rawValue:
                let ruleDisconnect = NEOnDemandRuleDisconnect()
                ruleDisconnect.interfaceTypeMatch = .wiFi
                ruleDisconnect.ssidMatch = [network]
                vpn.onDemandRules?.append(ruleDisconnect)
            default:
                let ruleIgnore = NEOnDemandRuleIgnore()
                ruleIgnore.interfaceTypeMatch = .wiFi
                ruleIgnore.ssidMatch = [network]
                vpn.onDemandRules?.append(ruleIgnore)
            }

        }

        //Next, apply rules for each network
        trustedNetworks.forEach { (key, value) in

            switch value {
            case NMTRules.alwaysConnect.rawValue:
                let ruleConnect = NEOnDemandRuleConnect()
                ruleConnect.interfaceTypeMatch = .wiFi
                ruleConnect.ssidMatch = [key]
                vpn.onDemandRules?.append(ruleConnect)
            case NMTRules.alwaysDisconnect.rawValue:
                let ruleDisconnect = NEOnDemandRuleDisconnect()
                ruleDisconnect.interfaceTypeMatch = .wiFi
                ruleDisconnect.ssidMatch = [key]
                vpn.onDemandRules?.append(ruleDisconnect)
            default:
                let ruleIgnore = NEOnDemandRuleIgnore()
                ruleIgnore.interfaceTypeMatch = .wiFi
                ruleIgnore.ssidMatch = [key]
                vpn.onDemandRules?.append(ruleIgnore)
            }

        }

        //Last, apply generic rules to WiFi
        switch rule {
        case NMTRules.alwaysConnect.rawValue:
            let ruleConnect = NEOnDemandRuleConnect()
            ruleConnect.interfaceTypeMatch = .wiFi
            vpn.onDemandRules?.append(ruleConnect)
        case NMTRules.alwaysDisconnect.rawValue:
            let ruleDisconnect = NEOnDemandRuleDisconnect()
            ruleDisconnect.interfaceTypeMatch = .wiFi
            vpn.onDemandRules?.append(ruleDisconnect)
        default:
            let ruleIgnore = NEOnDemandRuleIgnore()
            ruleIgnore.interfaceTypeMatch = .wiFi
            vpn.onDemandRules?.append(ruleIgnore)
        }

        let preferences = Client.preferences.editable()
        preferences.nmtTemporaryOpenNetworks = []
        preferences.commit()

    }

    private func configureOnDemandOnCellularNetworks(_ vpn: NEVPNManager) {
        #if os(iOS)
            let rules = Client.preferences.nmtGenericRules
            let cellularRule = rules[NMTType.cellular.rawValue]

            switch cellularRule {
            case NMTRules.alwaysConnect.rawValue:
                let ruleConnect = NEOnDemandRuleConnect()
                ruleConnect.interfaceTypeMatch = .cellular
                vpn.onDemandRules?.append(ruleConnect)
            case NMTRules.alwaysDisconnect.rawValue:
                let ruleDisconnect = NEOnDemandRuleDisconnect()
                ruleDisconnect.interfaceTypeMatch = .cellular
                vpn.onDemandRules?.append(ruleDisconnect)
            default:
                let ruleIgnore = NEOnDemandRuleIgnore()
                ruleIgnore.interfaceTypeMatch = .cellular
                vpn.onDemandRules?.append(ruleIgnore)
            }
        #endif
    }

    /// macOS has no cellular interface type: it drops it from a cellular rule, which then matches
    /// every network, Ethernet included. Macs get this rule instead.
    private func configureOnDemandOnEthernetNetworks(_ vpn: NEVPNManager) {
        // Without a stored rule, keep connecting as the catch-all rule this replaces did
        let ethernetRule = Client.preferences.nmtGenericRules[NMTType.ethernet.rawValue] ?? NMTRules.alwaysConnect.rawValue

        let rule: NEOnDemandRule
        switch ethernetRule {
        case NMTRules.alwaysConnect.rawValue: rule = NEOnDemandRuleConnect()
        case NMTRules.alwaysDisconnect.rawValue: rule = NEOnDemandRuleDisconnect()
        default: rule = NEOnDemandRuleIgnore()
        }
        rule.interfaceTypeMatch = .ethernetOnMac
        vpn.onDemandRules?.append(rule)
    }

    private func configureDefaultOnDemandRules(
        _ force: Bool,
        _ vpn: NEVPNManager,
        _ configuration: VPNConfiguration
    ) {
        if force {
            vpn.isOnDemandEnabled = configuration.isOnDemand
        } else {
            vpn.isOnDemandEnabled = vpn.isOnDemandEnabled && configuration.isOnDemand
        }
        if vpn.isOnDemandEnabled {
            vpn.onDemandRules = [NEOnDemandRuleConnect()]
        }
    }

}

extension NEOnDemandRuleInterfaceType {
    /// Wired Ethernet. The SDK only declares `.ethernet` for macOS, so a Mac Catalyst build can't
    /// name it, but macOS evaluates the rule and honours the raw value.
    static let ethernetOnMac = NEOnDemandRuleInterfaceType(rawValue: 1)!
}
