//
//  LoginWithCredentialsUseCase.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 27/11/23.
//  Copyright © 2023 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIABase
import PIALibrary

private let log = PIALogger.logger(for: LoginWithCredentialsUseCase.self)

protocol LoginWithCredentialsUseCaseType {
    @MainActor
    func execute(username: String, password: String) async -> Result<UserAccount, LoginError>
}

class LoginWithCredentialsUseCase: LoginWithCredentialsUseCaseType {
    private let accountProvider: AccountProvider
    private let errorMapper: LoginDomainErrorMapperType

    init(accountProvider: AccountProvider, errorMapper: LoginDomainErrorMapperType) {
        self.accountProvider = accountProvider
        self.errorMapper = errorMapper
    }

    @MainActor
    func execute(username: String, password: String) async -> Result<UserAccount, LoginError> {
        let request = LoginRequest(credentials: Credentials(username: username, password: password))

        log.info("Executing login with credentials")
        do throws(ClientError) {
            let userAccount = try await accountProvider.login(with: request).rejectingExpired()
            log.info("Login succeeded")
            return .success(userAccount)
        } catch {
            log.error("Login failed: \(error)")
            return .failure(errorMapper.map(error: error))
        }
    }
}
