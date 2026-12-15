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

    func login(with request: LoginRequest, _ callback: @escaping ClientCallback<UserAccount>) {}
    func login(with receiptRequest: LoginReceiptRequest, _ callback: @escaping ClientCallback<UserAccount>) {}
    func login(with linkToken: String, _ callback: @escaping ClientCallback<UserAccount>) {}
    func generateLoginQR() async throws(ClientError) -> LoginQRToken { throw .unsupported }
    func validateLoginQR(with qrToken: String, _ callback: ((String?, (any Error)?) -> Void)?) { callback?(nil, nil) }
    func refreshAccountInfo(_ callback: LibraryCallback<AccountInfo>?) {}
    func accountInformation(_ callback: ((AccountInfo?, Error?) -> Void)?) {}
    func update(
        with request: UpdateAccountRequest,
        resetPassword reset: Bool,
        andPassword password: String,
        _ callback: LibraryCallback<AccountInfo>?
    ) {}
    private(set) var logoutCount = 0

    func logout(_ callback: SuccessLibraryCallback?) {
        logoutCount += 1
    }
    func deleteAccount(_ callback: SuccessLibraryCallback?) {}
    func cleanDatabase() {}
    func featureFlags(_ callback: SuccessLibraryCallback?) { callback?(nil) }
    func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError> { .success([:]) }
    func purchase(plan: Plan) async -> Result<any InAppTransaction, ClientError> { .failure(.userCancelled) }
    func purchase(product: any InAppProduct) async -> Result<any InAppTransaction, ClientError> { .failure(.userCancelled) }
    func restorePurchases() async -> Result<JWS, ClientError> { .failure(.userCancelled) }
    func loginUsingMagicLink(withEmail email: String, _ callback: @escaping SuccessClientCallback) {}
    func signup(with request: SignupRequest, _ callback: LibraryCallback<UserAccount>?) {}
    func listRenewablePlans(_ callback: LibraryCallback<[Plan]>?) {}
    func subscriptionInformation(_ callback: LibraryCallback<AppStoreInformation>?) {}
    func renew(with request: RenewRequest, _ callback: LibraryCallback<UserAccount>?) {}
}
