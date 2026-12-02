//
//  SignupProgress+Live.swift
//  PIASignup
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

import Foundation
import PIALibrary

private let log = PIALogger.logger(for: SignupProgress.Dependencies.self)

extension SignupProgress.Dependencies {

    /// - Parameter signup: Creates the account (`AccountProvider.signup(with:)`). Passed in because
    ///   that call can't hop off the main actor with a non-`Sendable` provider.
    public static func live(
        signup: @MainActor @escaping () async -> Result<UserAccount, any Error>,
        emit: @MainActor @escaping (SignupProgress.Output) -> Void
    ) -> SignupProgress.Dependencies {
        SignupProgress.Dependencies(
            signup: {
                log.debug("Signing up...")
                switch await signup() {
                case .success(let user):
                    log.debug("Sign-up succeeded!")
                    return .success(user)
                case .failure(let error):
                    let mapped = SignupProgressError(error)
                    if mapped == .unreachable {
                        log.error("Failed to sign up: Internet is unreachable")
                    } else {
                        log.error("Failed to sign up (error: \(error))")
                    }
                    return .failure(mapped)
                }
            },
            emit: emit
        )
    }
}
