//
//  LegacyVPNProfilesType.swift
//  PIA VPN-tvOS
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation

protocol LegacyVPNProfilesType: Sendable {
    func isVPNConnected() async -> Bool
    func removeAll() async -> Bool
}
