//
//  SignupUseCaseTests.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 28/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import PIALibrary
import XCTest

@testable import PIA_VPN_tvOS

@MainActor
final class SignupUseCaseTests: XCTestCase {
    var accountProviderMock: AccountProviderMock!
    var sut: SignupUseCase!

    func instantiateSut(userResult: UserAccount?, errorResult: Error?) {
        accountProviderMock = AccountProviderMock(userResult: userResult, errorResult: errorResult)
        sut = SignupUseCase(accountProvider: accountProviderMock, errorMapper: SignupDomainErrorMapper())
    }

    override func tearDown() {
        accountProviderMock = nil
        sut = nil
    }

    func test_signup_returns_the_account_provider_userAccount() async throws {
        // GIVEN the account provider signs up successfully
        let stub = UserAccount.makeStub()
        instantiateSut(userResult: stub, errorResult: nil)

        // WHEN signup is executed
        let result = try await sut(email: "anEmail", transaction: nil)

        // THEN signup returns the provided userAccount
        XCTAssertEqual(result, stub)
        XCTAssertEqual(accountProviderMock.signupRequests.map(\.email), ["anEmail"])
    }

    func test_signup_throws_noReceipt_when_the_account_provider_finds_no_receipt() async {
        // GIVEN the account provider finds no receipt
        instantiateSut(userResult: nil, errorResult: ClientError.noReceipt)

        do {
            // WHEN signup is executed
            _ = try await sut(email: "anEmail", transaction: nil)
            XCTFail("Expected to throw an error")
        } catch {
            // THEN signup throws noReceipt
            XCTAssertEqual(error as? SignupError, .noReceipt)
        }
    }

    func test_signup_throws_a_generic_error_when_the_account_provider_fails() async {
        // GIVEN the account provider fails
        instantiateSut(userResult: nil, errorResult: ClientError.unexpectedReply)

        do {
            // WHEN signup is executed
            _ = try await sut(email: "anEmail", transaction: nil)
            XCTFail("Expected to throw an error")
        } catch {
            // THEN signup throws a generic error
            XCTAssertEqual(error as? SignupError, .generic)
        }
    }
}
