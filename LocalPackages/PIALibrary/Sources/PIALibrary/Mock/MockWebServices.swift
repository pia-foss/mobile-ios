//
//  MockWebServices.swift
//  PIALibrary
//
//  Created by Davide De Rosa on 10/2/17.
//  Copyright © 2020 Private Internet Access, Inc.
//
//  This file is part of the Private Internet Access iOS Client.
//
//  The Private Internet Access iOS Client is free software: you can redistribute it and/or
//  modify it under the terms of the GNU General Public License as published by the Free
//  Software Foundation, either version 3 of the License, or (at your option) any later version.
//
//  The Private Internet Access iOS Client is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
//  or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more
//  details.
//
//  You should have received a copy of the GNU General Public License along with the Private
//  Internet Access iOS Client.  If not, see <https://www.gnu.org/licenses/>.
//

import Foundation
import PIABase

final class MockWebServices: WebServices, @unchecked Sendable {

    var messageType: InAppMessageType = .view

    var credentials: (() -> Credentials)?

    var accountInfo: (() -> AccountInfo)?

    var appstoreInformationEligible: (() -> AppStoreInformation)?

    var appstoreInformationNotEligible: (() -> AppStoreInformation)?

    var appstoreInformationEligibleButDisabledFromBackend: (() -> AppStoreInformation)?

    var serversBundle: (() -> ServersBundle)?

    var dedicatedIPsHandler: (([String]) throws(ClientError) -> [DedicatedIPInformation])?

    var renewDedicatedIPError: ClientError?

    var fetchLoginQRHandler: (() throws(ClientError) -> LoginQRToken)?

    private(set) var renewedDedicatedIPTokens: [String] = []

    var vpnToken: String?

    var apiToken: String?

    // Like the real web services, a successful token call leaves the account with tokens, and
    // clearTokens() removes them.
    func migrateToken(token: String) async throws(ClientError) {
        storeMockTokens(username: "p0000000")
    }

    func token(credentials: Credentials) async throws(ClientError) {
        storeMockTokens(username: credentials.username)
    }

    func token(receipt: JWS) async throws(ClientError) {
        storeMockTokens(username: "p0000000")
    }

    private func storeMockTokens(username: String) {
        apiToken = "mock-api-token"
        vpnToken = "vpn_token_\(username):mock-vpn-password"
    }

    func info() async throws(ClientError) -> AccountInfo {
        let result = accountInfo?()
        let error: ClientError? = (result == nil) ? .unsupported : nil

        if let result {
            return result
        } else if let error {
            throw error
        } else {
            fatalError()
        }
    }

    func update(credentials: Credentials, resetPassword reset: Bool, email: String) async throws {}

    func loginLink(email: String) async throws(ClientError) {}

    func logout() async throws {}

    private(set) var clearTokensCount = 0

    func clearTokens() async {
        clearTokensCount += 1
        apiToken = nil
        vpnToken = nil
    }

    func deleteAccount() async throws {}

    func signup(with request: Signup) async throws -> SignupResponse {
        guard let result = credentials?() else {
            throw ClientError.unsupported
        }
        return .credentials(result)
    }

    func redeem(with request: Redeem, _ callback: ((Credentials?, Error?) -> Void)?) {
        let result = credentials?()
        let error: ClientError? = (result == nil) ? .unsupported : nil
        callback?(result, error)
    }

    func processPayment(credentials: Credentials, request: Payment) async throws {}

    func downloadServers(_ callback: ((ServersBundle?, Error?) -> Void)?) {
        let result = serversBundle?()
        let error: ClientError? = (result == nil) ? .unsupported : nil
        callback?(result, error)
    }

    func flagURL(for country: String) -> URL {
        return URL(fileURLWithPath: "")
    }

    func connectivityCheck() async -> Result<ConnectivityStatus, Error> {
        return .success(
            ConnectivityStatus(
                ipAddress: "8.8.8.8",
                countryCode: "US",
                isVPN: true
            )
        )
    }

    func submitDebugReport() async throws -> String {
        return ""
    }

    func subscriptionInformation(with receipt: JWS?) async throws -> AppStoreInformation? {
        let result = { () -> AppStoreInformation? in
            if let receipt = receipt {
                if receipt.isEmpty {
                    return self.appstoreInformationNotEligible?()
                } else {
                    return self.appstoreInformationEligibleButDisabledFromBackend?()
                }
            } else {
                return self.appstoreInformationEligible?()
            }
        }

        return result()
    }

    func featureFlags() async throws -> [String] {
        ["mock-test"]
    }

    func fetchLoginQR() async throws(ClientError) -> LoginQRToken {
        guard let fetchLoginQRHandler else { throw .unsupported }
        return try fetchLoginQRHandler()
    }

    func validateLoginQR(qrToken: String) async throws -> String {
        ""
    }

    func dedicatedIPs(tokens: [String]) async throws(ClientError) -> [DedicatedIPInformation] {
        try dedicatedIPsHandler?(tokens) ?? []
    }

    func renewDedicatedIP(token: String) async throws(ClientError) {
        renewedDedicatedIPTokens.append(token)
        if let renewDedicatedIPError {
            throw renewDedicatedIPError
        }
    }
}
