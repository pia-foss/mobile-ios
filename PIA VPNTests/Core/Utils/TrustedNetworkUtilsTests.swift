import PIALibrary
import Testing

@testable import PIA_VPN

extension ClientPreferencesTests {
    @Suite(.serialized)
    struct TrustedNetworkUtilsTests {

        /// Restored after each test instead of resetting every preference, which would wipe what other
        /// tests rely on.
        private let originalRulesEnabled = Client.preferences.nmtRulesEnabled
        private let originalGenericRules = Client.preferences.nmtGenericRules
        private let originalTrustedNetworkRules = Client.preferences.nmtTrustedNetworkRules

        @Test func unknownSSIDOnWiFiFollowsSecureWiFiRule() {
            applyRules(protectedWiFi: .alwaysDisconnect, cellular: .alwaysConnect)
            defer { resetRules() }

            #expect(TrustedNetworkUtils.isTrustedNetwork(ssid: nil, isOnWiFi: true, hasCellular: true))
        }

        @Test func unknownSSIDOnWiFiIgnoresCellularRule() {
            applyRules(protectedWiFi: .alwaysConnect, cellular: .alwaysDisconnect)
            defer { resetRules() }

            #expect(!TrustedNetworkUtils.isTrustedNetwork(ssid: nil, isOnWiFi: true, hasCellular: true))
        }

        @Test func offWiFiFollowsCellularRule() {
            applyRules(protectedWiFi: .alwaysConnect, cellular: .alwaysDisconnect)
            defer { resetRules() }

            #expect(TrustedNetworkUtils.isTrustedNetwork(ssid: nil, isOnWiFi: false, hasCellular: true))
        }

        @Test func offWiFiWithoutCellularFollowsEthernetRule() {
            applyRules(protectedWiFi: .alwaysConnect, cellular: .alwaysConnect, ethernet: .alwaysDisconnect)
            defer { resetRules() }

            #expect(TrustedNetworkUtils.isTrustedNetwork(ssid: nil, isOnWiFi: false, hasCellular: false))
            #expect(!TrustedNetworkUtils.isTrustedNetwork(ssid: nil, isOnWiFi: true, hasCellular: false))
        }

        @Test func offWiFiWithoutCellularIgnoresCellularRule() {
            applyRules(protectedWiFi: .alwaysDisconnect, cellular: .alwaysDisconnect)
            defer { resetRules() }

            // No Ethernet rule stored: Ethernet connects, as on installs from before the rule existed
            #expect(!TrustedNetworkUtils.isTrustedNetwork(ssid: nil, isOnWiFi: false, hasCellular: false))
            #expect(TrustedNetworkUtils.isTrustedNetwork(ssid: nil, isOnWiFi: true, hasCellular: false))
        }

        @Test func knownSSIDFollowsItsOwnRule() {
            applyRules(protectedWiFi: .alwaysConnect, cellular: .alwaysConnect, ssidRules: ["Home": .alwaysDisconnect])
            defer { resetRules() }

            #expect(TrustedNetworkUtils.isTrustedNetwork(ssid: "Home", isOnWiFi: true, hasCellular: true))
            #expect(!TrustedNetworkUtils.isTrustedNetwork(ssid: "Office", isOnWiFi: true, hasCellular: true))
        }

        @Test func disabledAutomationIsNeverTrusted() {
            applyRules(protectedWiFi: .alwaysDisconnect, cellular: .alwaysDisconnect, enabled: false)
            defer { resetRules() }

            #expect(!TrustedNetworkUtils.isTrustedNetwork(ssid: nil, isOnWiFi: true, hasCellular: true))
            #expect(!TrustedNetworkUtils.isTrustedNetwork(ssid: nil, isOnWiFi: false, hasCellular: true))
        }

        private func applyRules(
            protectedWiFi: NMTRules,
            cellular: NMTRules,
            ethernet: NMTRules? = nil,
            ssidRules: [String: NMTRules] = [:],
            enabled: Bool = true
        ) {
            let preferences = Client.preferences.editable()
            preferences.nmtRulesEnabled = enabled
            preferences.nmtGenericRules = [
                NMTType.protectedWiFi.rawValue: protectedWiFi.rawValue,
                NMTType.openWiFi.rawValue: NMTRules.alwaysConnect.rawValue,
                NMTType.cellular.rawValue: cellular.rawValue
            ]
            preferences.nmtGenericRules[NMTType.ethernet.rawValue] = ethernet?.rawValue
            preferences.nmtTrustedNetworkRules = ssidRules.mapValues(\.rawValue)
            preferences.commit()
        }

        private func resetRules() {
            let preferences = Client.preferences.editable()
            preferences.nmtRulesEnabled = originalRulesEnabled
            preferences.nmtGenericRules = originalGenericRules
            preferences.nmtTrustedNetworkRules = originalTrustedNetworkRules
            preferences.commit()
        }
    }
}
