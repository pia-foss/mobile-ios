//
//  LoginWithReceiptUseCase.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 20/5/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIABase
import PIALibrary

protocol LoginWithReceiptUseCaseType {
    @MainActor
    func callAsFunction() async throws -> UserAccount
}

class LoginWithReceiptUseCase: LoginWithReceiptUseCaseType {
    private let paymentProvider: PaymentProviderType
    private let accountProvider: AccountProvider
    private let errorMapper: LoginDomainErrorMapperType

    init(paymentProvider: PaymentProviderType, accountProvider: AccountProvider, errorMapper: LoginDomainErrorMapperType) {
        self.paymentProvider = paymentProvider
        self.accountProvider = accountProvider
        self.errorMapper = errorMapper
    }

    @MainActor
    func callAsFunction() async throws -> UserAccount {
        let receipt = try await refreshPaymentReceipt()
        do throws(ClientError) {
            return try await accountProvider.login(with: LoginReceiptRequest(receipt: receipt)).rejectingExpired()
        } catch {
            throw errorMapper.map(error: error)
        }
    }

    // PaymentProviderType is still callback-based (KM-19990).
    private func refreshPaymentReceipt() async throws -> JWS {
        try await withCheckedThrowingContinuation { continuation in
            paymentProvider.refreshPaymentReceipt { [errorMapper] result in
                switch result {
                case .success(let receipt):
                    continuation.resume(returning: receipt)
                case .failure(let error):
                    continuation.resume(throwing: errorMapper.map(error: error))
                }
            }
        }
    }
}
