//
//  AccountProvider.swift
//  PIA VPN
//
//  Created by Davide De Rosa on 12/16/17.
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
import PIALibrary

private let log = PIALogger.logger(for: AccountProvider.self)

extension AccountProvider {

    /// Refreshes the stored account info, and logs out if the server no longer authorizes the user.
    ///
    /// - Parameter notifyUnauthorized: Whether to post `PIAUnauthorized` before logging out. Pass `false` when
    ///   handling that notification, or it would trigger itself again.
    @MainActor
    func refreshAccount(notifyUnauthorized: Bool) {
        guard isLoggedIn else {
            return
        }

        Task { @MainActor in
            do throws(ClientError) {
                _ = try await accountInformation()
            } catch {
                guard isLoggedIn, error == .unauthorized else {
                    return
                }
                log.error("Account: Failed to refresh the account info, user is unauthorized. Logging out...")
                if notifyUnauthorized {
                    Macros.postNotification(.PIAUnauthorized)
                }
                await logout()
            }
        }
    }
}
