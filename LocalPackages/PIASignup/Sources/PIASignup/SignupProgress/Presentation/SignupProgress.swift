//
//  SignupProgress.swift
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

/// Creates the account for a purchase (or a restored one), and tells the person when that fails.
public enum SignupProgress {}

extension SignupProgress {

    public enum Phase: Equatable, Sendable {
        /// Not started yet: the screen starts the signup once it appears.
        case idle
        /// The account is being created.
        case creating
        /// The backend refused the signup. Nothing to retry; the person closes the flow.
        case failed
        /// No connection. The person can try again once they are back online.
        case unreachable
    }

    public struct State: Equatable, Sendable {
        public var phase: Phase

        public init(phase: Phase = .idle) {
            self.phase = phase
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case signupResponse(Result<UserAccount, SignupProgressError>)
        case retryTapped
        case closeTapped
    }

    /// Everything the screen asks its host to do.
    public enum Output: Equatable, Sendable {
        /// The account exists; the host decides what comes next.
        case didSignup(UserAccount)
        /// The person gave up after a failure; the host ends the flow.
        case close
    }

    public struct Dependencies: Sendable {
        /// Creates the account.
        public var signup: @MainActor () async -> Result<UserAccount, SignupProgressError>
        public var emit: @MainActor (Output) -> Void

        public init(
            signup: @MainActor @escaping () async -> Result<UserAccount, SignupProgressError>,
            emit: @MainActor @escaping (Output) -> Void
        ) {
            self.signup = signup
            self.emit = emit
        }
    }
}
