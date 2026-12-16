//
//  SignupUseCase.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 27/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

protocol SignupUseCaseType {
    @MainActor
    func callAsFunction(email: String, transaction: InAppTransaction?) async throws -> UserAccount
}

class SignupUseCase: SignupUseCaseType {
    private let accountProvider: AccountProvider
    private let errorMapper: SignupDomainErrorMapper

    init(accountProvider: AccountProvider, errorMapper: SignupDomainErrorMapper) {
        self.accountProvider = accountProvider
        self.errorMapper = errorMapper
    }

    /// - Throws: `SignupError`.
    @MainActor
    func callAsFunction(email: String, transaction: InAppTransaction?) async throws -> UserAccount {
        do {
            return try await accountProvider.signup(with: SignupRequest(email: email, transaction: transaction))
        } catch {
            throw errorMapper.map(error: error)
        }
    }
}
