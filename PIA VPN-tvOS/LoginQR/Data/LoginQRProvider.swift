//
//  LoginQRProvider.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 5/3/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

class LoginQRProvider: ValidateLoginQRCodeProviderType {
    private static let pollingInterval: UInt64 = 5_000_000_000  // 5s

    private let errorMapper: LoginQRErrorMapper
    private let accountProvider: AccountProvider

    init(errorMapper: LoginQRErrorMapper, accountProvider: AccountProvider) {
        self.errorMapper = errorMapper
        self.accountProvider = accountProvider
    }

    /// Polls until the QR code is scanned and approved, or until it expires.
    @MainActor
    func validateLoginQRCodeToken(_ qrCodeToken: LoginQRCode) async throws -> String {
        while true {
            try await Task.sleep(nanoseconds: Self.pollingInterval)

            if let apiToken = try? await accountProvider.validateLoginQR(with: qrCodeToken.token) {
                return apiToken
            }
            if qrCodeToken.expiresAt.timeIntervalSinceNow <= 0 {
                throw errorMapper.map(error: ClientError.expired)
            }
        }
    }
}

extension LoginQRProvider: GenerateLoginQRCodeProviderType {
    func generateLoginQRCodeToken() async throws -> LoginQRCode {
        let token = try await accountProvider.generateLoginQR()
        return LoginQRCode(token: token.token, expiresAt: token.expiresAt)
    }
}
