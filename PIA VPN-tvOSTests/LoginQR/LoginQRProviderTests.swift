//
//  LoginQRProviderTests.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 12/3/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Combine
import PIALibrary
import XCTest

@testable import PIA_VPN_tvOS

final class LoginQRProviderTests: XCTestCase {
    class Fixture {
        let errorMapper = LoginQRErrorMapper()
        var accountProviderMock: AccountProviderMock!
    }

    var fixture: Fixture!
    var sut: LoginQRProvider!

    func instantiateSut(
        generateLoginQRResult: Result<LoginQRToken, ClientError> = .failure(.unsupported),
        apiToken: String? = nil,
        accountProviderErrorResult: Error? = nil
    ) {
        fixture.accountProviderMock = AccountProviderMock(userResult: nil, errorResult: accountProviderErrorResult)
        fixture.accountProviderMock.apiToken = apiToken
        fixture.accountProviderMock.generateLoginQRResult = generateLoginQRResult
        sut = LoginQRProvider(
            errorMapper: fixture.errorMapper,
            accountProvider: fixture.accountProviderMock)
    }

    override func setUp() {
        fixture = Fixture()
    }

    override func tearDown() {
        fixture = nil
        sut = nil
    }

    func test_generateLoginQRCodeToken_maps_the_generated_token() async {
        // GIVEN
        let expiresAt = Date.makeISO8601Date(string: "2024-03-15T16:43:24Z")!
        instantiateSut(
            generateLoginQRResult: .success(LoginQRToken(token: "f1ecc01aff18fe7", expiresAt: expiresAt)))

        var loginToken: LoginQRCode?

        // WHEN
        do {
            loginToken = try await sut.generateLoginQRCodeToken()
        } catch {
            XCTFail("Expected success, got error \(error)")
        }

        // THEN
        XCTAssertEqual(loginToken?.token, "f1ecc01aff18fe7")
        XCTAssertEqual(loginToken?.url, URL(string: "piavpn:loginqr?token=f1ecc01aff18fe7"))
        XCTAssertEqual(loginToken?.expiresAt, expiresAt)
    }

    func test_generateLoginQRCodeToken_fails_when_generating_the_token_fails() async throws {
        // GIVEN
        instantiateSut(generateLoginQRResult: .failure(.malformedResponseData))

        var loginToken: LoginQRCode?
        var capturedError: Error?

        // WHEN
        do {
            loginToken = try await sut.generateLoginQRCodeToken()
            XCTFail("Expected error, got success")
        } catch {
            capturedError = error
        }

        // THEN
        let error = try XCTUnwrap(capturedError as? ClientError)
        XCTAssertNil(loginToken)
        XCTAssertEqual(error, ClientError.malformedResponseData)
    }

    func test_validateLoginQRCodeToken_returns_the_api_token_when_validation_succeeds() async {
        // GIVEN
        instantiateSut(apiToken: "apiToken")
        var capturedApiToken: String?
        let loginQRCode = LoginQRCode(token: "dasdqe", expiresAt: Date.makeISO8601Date(string: "2024-05-28T00:00:00Z")!)

        // WHEN
        do {
            capturedApiToken = try await sut.validateLoginQRCodeToken(loginQRCode)
        } catch {
            XCTFail("Expected success, got error \(error)")
        }

        // THEN
        XCTAssertEqual(capturedApiToken, "apiToken")
    }

    func test_validateLoginQRCodeToken_fails_as_expired_when_no_api_token_is_returned() async throws {
        // GIVEN
        instantiateSut()

        let loginQRCode = LoginQRCode(token: "dasdqe", expiresAt: Date.makeISO8601Date(string: "2023-05-28T00:00:00Z")!)
        var capturedApiToken: String?
        var capturedError: Error?

        // WHEN
        do {
            capturedApiToken = try await sut.validateLoginQRCodeToken(loginQRCode)
            XCTFail("Expected error, got success")
        } catch {
            capturedError = error
        }

        // THEN
        let error = try XCTUnwrap(capturedError as? LoginQRCodeError)
        XCTAssertNil(capturedApiToken)
        XCTAssertEqual(error, LoginQRCodeError.expired)
    }

    func test_validateLoginQRCodeToken_fails_as_expired_when_validation_fails() async throws {
        // GIVEN
        instantiateSut(accountProviderErrorResult: ClientError.malformedResponseData)

        let loginQRCode = LoginQRCode(token: "dasdqe", expiresAt: Date.makeISO8601Date(string: "2023-05-28T00:00:00Z")!)
        var capturedApiToken: String?
        var capturedError: Error?

        // WHEN
        do {
            capturedApiToken = try await sut.validateLoginQRCodeToken(loginQRCode)
            XCTFail("Expected error, got success")
        } catch {
            capturedError = error
        }

        // THEN
        let error = try XCTUnwrap(capturedError as? LoginQRCodeError)
        XCTAssertNil(capturedApiToken)
        XCTAssertEqual(error, LoginQRCodeError.expired)
    }
}
