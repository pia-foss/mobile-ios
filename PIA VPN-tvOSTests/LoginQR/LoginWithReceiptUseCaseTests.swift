//
//  LoginWithReceiptUseCaseTests.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 21/5/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import PIABase
import PIALibrary
import XCTest

@testable import PIA_VPN_tvOS

@MainActor
final class LoginWithReceiptUseCaseTests: XCTestCase {
    class Fixture {
        var paymentProviderMock: PaymentProviderMock!
        var accountProviderMock: AccountProviderMock!
        var errorMapper = LoginDomainErrorMapper()
    }

    var fixture: Fixture!
    var sut: LoginWithReceiptUseCase!

    func instantiateSut(paymentProviderResult: Result<JWS, Error>, loginProviderResult: Result<UserAccount, ClientError>) {
        fixture.paymentProviderMock = PaymentProviderMock(result: paymentProviderResult)
        switch loginProviderResult {
        case .success(let user):
            fixture.accountProviderMock = AccountProviderMock(userResult: user, errorResult: nil)
        case .failure(let error):
            fixture.accountProviderMock = AccountProviderMock(userResult: nil, errorResult: error)
        }

        sut = LoginWithReceiptUseCase(
            paymentProvider: fixture.paymentProviderMock,
            accountProvider: fixture.accountProviderMock,
            errorMapper: fixture.errorMapper)
    }

    override func setUp() {
        fixture = Fixture()
    }

    override func tearDown() {
        fixture = nil
        sut = nil
    }

    func test_login_succeeds_when_paymentProvider_completes_with_receipt_and_loginprovider_completes_with_success() async throws {
        // GIVEN
        let receipt = JWS("jws-transaction")!
        let user = UserAccount.makeStub()

        instantiateSut(
            paymentProviderResult: .success(receipt),
            loginProviderResult: .success(user))

        // WHEN
        let userAccount = try await sut()

        // THEN
        XCTAssertEqual(userAccount, user)
        XCTAssertEqual(fixture.accountProviderMock.loginReceiptRequests.map(\.receipt.value), [receipt.value])
    }

    func test_login_fails_with_expired_when_the_account_is_expired() async throws {
        // GIVEN
        instantiateSut(
            paymentProviderResult: .success(JWS("jws-transaction")!),
            loginProviderResult: .success(UserAccount.makeExpiredStub()))

        // WHEN
        do {
            _ = try await sut()
            XCTFail("Expected error, got success")
        } catch {
            // THEN
            XCTAssertEqual(error as? LoginError, .expired)
        }
    }

    func test_login_fails_when_paymentProvider_completes_with_failure() async throws {
        // GIVEN
        let user = UserAccount.makeStub()

        instantiateSut(
            paymentProviderResult: .failure(ClientError.expired),
            loginProviderResult: .success(user))

        var capturedError: Error?

        // WHEN
        do {
            _ = try await sut()
            XCTFail("Expected error, got success")
        } catch {
            capturedError = error
        }

        // THEN
        let error = try XCTUnwrap(capturedError as? LoginError)
        XCTAssertEqual(error, .expired)
    }

    func test_login_fails_when_paymentProvider_completes_with_receipt_and_loginprovider_completes_with_failure() async throws {
        // GIVEN
        let receipt = JWS("jws-transaction")!
        instantiateSut(
            paymentProviderResult: .success(receipt),
            loginProviderResult: .failure(ClientError.expired))

        var capturedError: Error?

        // WHEN
        do {
            _ = try await sut()
            XCTFail("Expected error, got success")
        } catch {
            capturedError = error
        }

        // THEN
        let error = try XCTUnwrap(capturedError as? LoginError)
        XCTAssertEqual(error, .expired)
    }

}
