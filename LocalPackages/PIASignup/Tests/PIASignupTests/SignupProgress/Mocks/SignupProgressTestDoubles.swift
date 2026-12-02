//
//  SignupProgressTestDoubles.swift
//  PIASignupTests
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

import PIALibrary

@testable import PIASignup

extension UserAccount {
    static let stub = UserAccount(credentials: Credentials(username: "p1234567", password: "secret"), info: nil)
}

@MainActor
final class SignupProgressDependencySpy {
    /// Answers each signup call in turn; the last one repeats.
    var signupResults: [Result<UserAccount, SignupProgressError>] = [.success(.stub)]
    private(set) var signupCallCount = 0
    private(set) var emittedOutputs: [SignupProgress.Output] = []

    func makeDependencies() -> SignupProgress.Dependencies {
        .init(
            signup: { [self] in
                let result = signupResults[min(signupCallCount, signupResults.count - 1)]
                signupCallCount += 1
                return result
            },
            emit: { [self] output in emittedOutputs.append(output) }
        )
    }
}
