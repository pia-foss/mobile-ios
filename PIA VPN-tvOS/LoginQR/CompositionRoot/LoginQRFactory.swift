//
//  LoginQRFactory.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 4/3/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

class LoginQRFactory {
    static func makeLoginQRView() -> LoginQRContainerView {
        LoginQRContainerView(viewModel: makeLoginQRViewModel())
    }

    private static func makeLoginQRViewModel() -> LoginQRViewModel {
        LoginQRViewModel(
            generateLoginQRCode: makeGenerateLoginQRCodeUseCase(),
            validateLoginQRCode: makeValidateLoginQRCodeUseCase(),
            loginWithReceipt: makeloginWithReceiptUseCase(),
            onSuccessAction: {
                AppRouter.navigateToConnectionstatsDestinationAction()
            },
            onNavigateAction: {
                AppRouter.navigateToRoot()
                AppRouter.navigateToLoginWithCredentialsDestinationAction()
            })
    }

    private static func makeGenerateLoginQRCodeUseCase() -> GenerateLoginQRCodeUseCaseType {
        GenerateLoginQRCodeUseCase(generateLoginQRCodeProvider: makeLoginQRProvider())
    }

    private static func makeLoginQRProvider() -> LoginQRProvider {
        LoginQRProvider(
            errorMapper: LoginQRErrorMapper(),
            accountProvider: Client.providers.accountProvider)
    }

    private static func makeValidateLoginQRCodeUseCase() -> ValidateLoginQRCodeUseCaseType {
        ValidateLoginQRCodeUseCase(
            accountProviderType: Client.providers.accountProvider,
            validateLoginQRCodeProvider: makeLoginQRProvider())
    }

    private static func makeloginWithReceiptUseCase() -> LoginWithReceiptUseCaseType {
        LoginWithReceiptUseCase(
            paymentProvider: makePaymentProvider(),
            accountProvider: Client.providers.accountProvider,
            errorMapper: LoginDomainErrorMapper())
    }

    private static func makePaymentProvider() -> PaymentProviderType {
        PaymentProvider(store: Client.store)
    }
}
