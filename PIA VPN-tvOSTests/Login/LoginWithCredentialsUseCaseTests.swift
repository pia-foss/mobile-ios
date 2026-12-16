//
//  LoginWithCredentialsUseCaseTests.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 4/12/23.
//  Copyright © 2023 Private Internet Access Inc. All rights reserved.
//

import PIALibrary
import XCTest

@testable import PIA_VPN_tvOS

final class LoginWithCredentialsUseCaseTests: XCTestCase {

    @MainActor
    private func login(userResult: UserAccount?, errorResult: Error?) async -> (Result<UserAccount, LoginError>, AccountProviderMock) {
        let accountProvider = AccountProviderMock(userResult: userResult, errorResult: errorResult)
        let sut = LoginWithCredentialsUseCase(accountProvider: accountProvider, errorMapper: LoginDomainErrorMapper())
        return (await sut.execute(username: "user", password: "pass"), accountProvider)
    }

    @MainActor
    func test_login_succeeds_when_accountprovider_returns_a_user() async {
        let user = UserAccount.makeStub()

        let (result, accountProvider) = await login(userResult: user, errorResult: nil)

        XCTAssertEqual(result, .success(user))
        XCTAssertEqual(accountProvider.loginRequests.map(\.credentials.username), ["user"])
        XCTAssertEqual(accountProvider.loginRequests.map(\.credentials.password), ["pass"])
    }

    @MainActor
    func test_login_fails_when_accountprovider_throws() async {
        let (result, _) = await login(userResult: UserAccount.makeStub(), errorResult: ClientError.unauthorized)

        XCTAssertEqual(result, .failure(.unauthorized))
    }

    @MainActor
    func test_login_fails_with_expired_when_the_account_is_expired() async {
        let (result, _) = await login(userResult: UserAccount.makeExpiredStub(), errorResult: nil)

        XCTAssertEqual(result, .failure(.expired))
    }

    @MainActor
    func test_login_fails_when_accountprovider_returns_no_user() async {
        let (result, _) = await login(userResult: nil, errorResult: nil)

        guard case .failure(.generic) = result else {
            return XCTFail("Expected a generic failure, got \(result)")
        }
    }
}
