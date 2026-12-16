//
//  UserAccount+RejectingExpired.swift
//  PIA VPN-tvOS
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

extension UserAccount {
    /// tvOS shows its own screen for an expired account, so logging in with one fails.
    func rejectingExpired() throws(ClientError) -> UserAccount {
        if let info, info.isExpired {
            throw .expired
        }
        return self
    }
}
