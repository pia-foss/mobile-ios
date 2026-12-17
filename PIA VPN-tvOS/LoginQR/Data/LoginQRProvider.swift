//
//  LoginQRProvider.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 5/3/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Combine
import Foundation
import PIALibrary

class LoginQRProvider: ValidateLoginQRCodeProviderType {
    private let errorMapper: LoginQRErrorMapper
    private var timer: Publishers.Autoconnect<Timer.TimerPublisher>?
    private var cancellable: Cancellable?
    private let accountProvider: AccountProvider

    init(errorMapper: LoginQRErrorMapper, accountProvider: AccountProvider) {
        self.errorMapper = errorMapper
        self.accountProvider = accountProvider
    }

    func validateLoginQRCodeToken(_ qrCodeToken: LoginQRCode) async throws -> String {
        return try await withCheckedThrowingContinuation { continuation in
            validateLoginQRCodeToken(qrCodeToken) { [weak self] result in
                guard let self = self else { return }

                switch result {
                case let .success(userToken):
                    continuation.resume(returning: userToken)
                case let .failure(error):
                    continuation.resume(throwing: errorMapper.map(error: error))
                }
            }
        }
    }

    private func stopTimer() {
        cancellable?.cancel()
        timer = nil
    }

    private func validateLoginQRCodeToken(_ qrCodeToken: LoginQRCode, completion: @escaping (Result<String, ClientError>) -> Void) {
        var isValidating = false

        timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()
        cancellable = timer?.sink(receiveValue: { [weak self] _ in
            guard let self = self else { return }
            if isValidating { return }
            isValidating = true

            accountProvider.validateLoginQR(with: qrCodeToken.token) { [weak self] apiToken, error in
                guard let self = self else { return }

                if let apiToken {
                    self.stopTimer()
                    completion(.success(apiToken))
                    return
                } else {
                    if qrCodeToken.expiresAt.timeIntervalSinceNow <= 0 {
                        if self.timer != nil {
                            completion(.failure(ClientError.expired))
                        }
                        self.stopTimer()
                    }
                }
                isValidating = false
            }
        })
    }

    deinit {
        stopTimer()
    }
}

extension LoginQRProvider: GenerateLoginQRCodeProviderType {
    func generateLoginQRCodeToken() async throws -> LoginQRCode {
        let token = try await accountProvider.generateLoginQR()
        return LoginQRCode(token: token.token, expiresAt: token.expiresAt)
    }
}
