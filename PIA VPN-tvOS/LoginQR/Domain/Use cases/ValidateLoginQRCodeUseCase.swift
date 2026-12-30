//
//  ValidateLoginQRCodeUseCase.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 5/3/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

protocol ValidateLoginQRCodeUseCaseType {
    @MainActor
    func callAsFunction(qrCodeToken: LoginQRCode) async throws
}

class ValidateLoginQRCodeUseCase: ValidateLoginQRCodeUseCaseType {
    private let accountProviderType: AccountProvider
    private let validateLoginQRCodeProvider: ValidateLoginQRCodeProviderType

    init(accountProviderType: AccountProvider, validateLoginQRCodeProvider: ValidateLoginQRCodeProviderType) {
        self.accountProviderType = accountProviderType
        self.validateLoginQRCodeProvider = validateLoginQRCodeProvider
    }

    @MainActor
    func callAsFunction(qrCodeToken: LoginQRCode) async throws {
        let apiToken = try await validateLoginQRCodeProvider.validateLoginQRCodeToken(qrCodeToken)
        _ = try await accountProviderType.login(with: apiToken)
    }
}
