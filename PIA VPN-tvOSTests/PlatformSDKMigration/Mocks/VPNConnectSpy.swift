//
//  VPNConnectSpy.swift
//  PIA VPN-tvOSTests
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation

class VPNConnectSpy {

    private(set) var callAttempt = 0

    var wasCalled: Bool {
        callAttempt > 0
    }

    func connect() {
        callAttempt += 1
    }
}
