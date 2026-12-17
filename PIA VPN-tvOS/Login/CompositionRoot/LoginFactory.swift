//
//  LoginFactory.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 4/12/23.
//  Copyright © 2023 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

class LoginFactory {
    static func makeLoginView() -> LoginView {
        LoginView(viewModel: makeLoginViewModel())
    }

    private static func makeLoginViewModel() -> LoginViewModel {
        LoginViewModel(
            loginWithCredentialsUseCase: makeLoginWithCredentialsUseCase(),
            checkLoginAvailability: CheckLoginAvailability(),
            validateLoginCredentials: ValidateCredentialsFormat(),
            errorHandler: makeLoginViewModelErrorHandler(),
            onSuccessAction: .navigate(router: AppRouter.shared, destination: OnboardingDestinations.connectionstats),
            onExpiredAction: .navigate(router: AppRouter.shared, destination: AuthenticationDestinations.expired))
    }

    private static func makeLoginWithCredentialsUseCase() -> LoginWithCredentialsUseCaseType {
        LoginWithCredentialsUseCase(
            accountProvider: Client.providers.accountProvider,
            errorMapper: LoginDomainErrorMapper())
    }

    private static func makeLoginViewModelErrorHandler() -> LoginViewModelErrorHandlerType {
        LoginViewModelErrorHandler(errorMapper: LoginPresentableErrorMapper())
    }
}
