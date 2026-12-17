//
//  ActivateDIPTokenUseCaseTests.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 14/2/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import PIADedicatedIP
import PIALibrary
import XCTest

@testable import PIADedicatedIP
@testable import PIA_VPN_tvOS

final class ActivateDIPTokenUseCaseTests: XCTestCase {
    private var serverProvider: ServerProviderStub!
    private var sut: ActivateDIPTokenUseCase!

    override func setUp() {
        serverProvider = ServerProviderStub()
        sut = ActivateDIPTokenUseCase(serverProvider: serverProvider)
    }

    override func tearDown() {
        serverProvider = nil
        sut = nil
    }

    func test_activateDIPToken_succeeds_when_the_server_is_active() async throws {
        // GIVEN
        serverProvider.activationResult = .success(makeServer(status: .active))

        // WHEN
        let server = try await sut(token: "token").get()

        // THEN
        XCTAssertEqual(server.dipStatus, .active)
        XCTAssertEqual(serverProvider.activatedTokens, ["token"])
    }

    func test_activateDIPToken_fails_as_expired_when_the_token_is_expired() async {
        serverProvider.activationResult = .success(makeServer(status: .expired))

        let error = await activationError()

        XCTAssertEqual(error, .expired)
    }

    func test_activateDIPToken_fails_as_invalid_when_the_token_is_invalid() async {
        serverProvider.activationResult = .success(makeServer(status: .invalid))

        let error = await activationError()

        XCTAssertEqual(error, .invalid)
    }

    func test_activateDIPToken_fails_as_generic_when_the_status_is_error() async {
        serverProvider.activationResult = .success(makeServer(status: .error))

        let error = await activationError()

        XCTAssertEqual(error, .generic(nil))
    }

    func test_activateDIPToken_fails_as_generic_when_the_server_provider_throws() async {
        serverProvider.activationResult = .failure(.backendUnavailable)

        let error = await activationError()

        guard case .generic(let underlying) = error else {
            return XCTFail("Expected a generic error, got \(String(describing: error))")
        }
        XCTAssertEqual(underlying as? ClientError, .backendUnavailable)
    }

    func test_activateDIPToken_fails_without_activating_when_a_dedicated_ip_is_already_active() async {
        serverProvider.dipTokens = ["existing-token"]
        serverProvider.activationResult = .success(makeServer(status: .active))

        let error = await activationError()

        XCTAssertEqual(error, .alreadyHasOne)
        XCTAssertEqual(serverProvider.activatedTokens, [])
    }

    private func activationError() async -> DedicatedIPError? {
        guard case .failure(let error) = await sut(token: "token") else {
            return nil
        }
        return error
    }

    private func makeServer(status: DedicatedIPStatus) -> Server {
        Server(serial: "", name: "", country: "", hostname: "", pingAddress: nil, dipStatus: status, regionIdentifier: "")
    }
}

extension DedicatedIPError: @retroactive Equatable {
    public static func == (lhs: PIADedicatedIP.DedicatedIPError, rhs: PIADedicatedIP.DedicatedIPError) -> Bool {
        switch (lhs, rhs) {
        case (.expired, .expired), (.invalid, .invalid), (.alreadyHasOne, .alreadyHasOne), (.generic, .generic):
            return true
        default:
            return false
        }
    }
}
