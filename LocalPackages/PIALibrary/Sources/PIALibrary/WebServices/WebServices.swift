//
//  WebServices.swift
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

protocol WebServicesConsumer: Sendable {
    var webServices: WebServices { get }
}

protocol WebServices: AnyObject, Sendable {

    // MARK: Account

    func migrateToken(token: String) async throws(ClientError)

    func token(credentials: Credentials) async throws(ClientError)

    func token(receipt: JWS) async throws(ClientError)

    func generateLoginQR() async throws(ClientError) -> LoginQRToken

    func validateLoginQR(qrToken: String) async throws -> String

    func info() async throws(ClientError) -> AccountInfo

    func update(credentials: Credentials, resetPassword reset: Bool, email: String) async throws

    func loginLink(email: String) async throws(ClientError)

    /// The token to use for protocol authentication.
    var vpnToken: String? { get }

    /// The token to use for api authentication.
    var apiToken: String? { get }

    /**
         Invalidates the access token
     */
    func logout() async throws

    /// Clears the stored tokens without contacting the server.
    func clearTokens() async

    /**
         Deletes the user accout on PIA servers.
         - Parameter callback: Returns an `Bool` if the API returns a success.
     */
    func deleteAccount() async throws

    func signup(with request: Signup) async throws -> SignupResponse

    func processPayment(credentials: Credentials, request: Payment) async throws

    // MARK: Dedicated IP

    func dedicatedIPs(tokens: [String]) async throws(ClientError) -> [DedicatedIPInformation]

    func renewDedicatedIP(token: String) async throws(ClientError)

    // MARK: Store

    func subscriptionInformation(with receipt: JWS?) async throws -> AppStoreInformation?

    // MARK: Ephemeral

    func downloadServers() async throws(ClientError) -> ServersBundle

    func connectivityCheck() async -> Result<ConnectivityStatus, Error>

    func submitDebugReport() async throws -> String

    func featureFlags() async throws -> [String]
}
