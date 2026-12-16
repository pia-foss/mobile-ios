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

    @MainActor
    func retrieveAccount() {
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
                log.error("Account: Failed to retrieve the account info, user is unauthorized. Logging out...")
                Macros.postNotification(.PIAUnauthorized)
                await logout()
            }
        }
    }

    @MainActor
    func refreshAndLogoutUnauthorized() {
        guard isLoggedIn else {
            return
        }

        Task { @MainActor in
            do throws(ClientError) {
                try await refreshAccountInfo()
            } catch {
                guard isLoggedIn, error == .unauthorized else {
                    return
                }
                log.error("Account: Failed to refresh account info, user is unauthorized. Logging out...")
                await logout()
            }
        }
    }
}
