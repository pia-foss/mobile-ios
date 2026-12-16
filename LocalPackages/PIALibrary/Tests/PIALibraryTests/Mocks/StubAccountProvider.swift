//
//  StubAccountProvider.swift
//  PIALibraryTests
//
//  Copyright © 2026 Private Internet Access, Inc.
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
import StoreKit

@testable import PIALibrary

/// An account with settable login state and tokens, and no persistence or network.
final class StubAccountProvider: AccountProvider {
    var isLoggedIn = false
    var currentUser: UserAccount?
    var vpnToken: String?
    var vpnTokenUsername: String?
    var vpnTokenPassword: String?
    var publicUsername: String?

    var planProducts: [Plan: any InAppProduct]? { nil }
    var shouldCleanAccount: Bool { false }
    var oldToken: String? { nil }
    var apiToken: String? { nil }
    var currentPasswordReference: Data? { nil }

    func login(with request: LoginRequest) async throws(ClientError) -> UserAccount { throw .unsupported }
    func login(with receiptRequest: LoginReceiptRequest) async throws(ClientError) -> UserAccount { throw .unsupported }
    func login(with linkToken: String) async throws(ClientError) -> UserAccount { throw .unsupported }
    func generateLoginQR() async throws(ClientError) -> LoginQRToken { throw .unsupported }
    func validateLoginQR(with qrToken: String) async throws -> String { throw ClientError.unsupported }
    func refreshAccountInfo() async throws(ClientError) -> AccountInfo { throw .unsupported }
    func accountInformation() async throws(ClientError) -> AccountInfo { throw .unsupported }
    func update(
        with request: UpdateAccountRequest,
        resetPassword reset: Bool,
        andPassword password: String
    ) async throws -> AccountInfo? { nil }
    private(set) var logoutCount = 0

    func logout() async {
        logoutCount += 1
    }
    func deleteAccount() async throws {}
    func cleanDatabase() async {}
    func featureFlags() async throws {}
    func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError> { .success([:]) }
    func purchase(plan: Plan) async -> Result<any InAppTransaction, ClientError> { .failure(.userCancelled) }
    func purchase(product: any InAppProduct) async -> Result<any InAppTransaction, ClientError> { .failure(.userCancelled) }
    func restorePurchases() async -> Result<JWS, ClientError> { .failure(.userCancelled) }
    func loginUsingMagicLink(withEmail email: String) async throws(ClientError) {}
    func signup(with request: SignupRequest) async throws -> UserAccount { throw ClientError.unsupported }
    func listRenewablePlans() async throws -> [Plan] { [] }
    func subscriptionInformation() async throws -> AppStoreInformation? { nil }
    func renew(with request: RenewRequest) async throws -> UserAccount { throw ClientError.unsupported }
}
