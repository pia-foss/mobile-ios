//
//  AccountProviderMock.swift
//  PIA VPNTests
//
//  Created by Laura S on 12/20/23.
//  Copyright © 2023 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIABase
import PIALibrary
import StoreKit
import XCTest

#if os(iOS)
    @testable import PIA_VPN

    final class AccountProviderMock: AccountProvider {
        var publicUsername: String? = nil
        var currentUser: UserAccount? = nil
        var isLoggedIn: Bool = false

        var isExpired: Bool {
            get {
                currentUser?.info?.isExpired ?? false
            }
            set {
                if newValue {
                    currentUser = UserAccount.makeExpiredStub()
                } else {
                    currentUser = UserAccount.makeStub()
                }
            }
        }

        private(set) var logoutCalled = false
        private(set) var logoutCalledAttempt = 0
        private(set) var loginWithTokenCalledAttempt = 0
        func logout(_ callback: ((Error?) -> Void)?) {
            logoutCalled = true
            logoutCalledAttempt += 1
        }

        func login(with linkToken: String, _ callback: @escaping ClientCallback<UserAccount>) {
            loginWithTokenCalledAttempt += 1
        }

        private(set) var accountInformationCalledAttempt = 0
        var accountInformationResult: AccountInfo?
        var accountInformationError: Error?
        func accountInformation(_ callback: ((AccountInfo?, Error?) -> Void)?) {
            accountInformationCalledAttempt += 1
            callback?(accountInformationResult, accountInformationError)
        }

        var planProducts: [Plan: InAppProduct]?
        var shouldCleanAccount: Bool = true
        var oldToken: String?
        var apiToken: String?
        var vpnToken: String?
        var vpnTokenUsername: String?
        var vpnTokenPassword: String?
        var currentPasswordReference: Data?

        func login(with request: LoginRequest, _ callback: @escaping ClientCallback<UserAccount>) {}
        /// What `signup` calls back with; it doesn't call back while `nil`.
        var signupResult: (user: UserAccount?, error: Error?)?
        func signup(with request: SignupRequest, _ callback: LibraryCallback<UserAccount>?) {
            guard let signupResult else { return }
            callback?(signupResult.user, signupResult.error)
        }
        func subscriptionInformation(_ callback: LibraryCallback<AppStoreInformation>?) {}
        func login(with receiptRequest: LoginReceiptRequest, _ callback: @escaping ClientCallback<UserAccount>) {}
        func refreshAccountInfo(_ callback: LibraryCallback<AccountInfo>?) {}
        func update(with request: UpdateAccountRequest, resetPassword reset: Bool, andPassword password: String, _ callback: LibraryCallback<AccountInfo>?) {}
        func deleteAccount(_ callback: SuccessLibraryCallback?) {}
        func cleanDatabase() {}
        func featureFlags(_ callback: SuccessLibraryCallback?) {}
        func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError> { .success([:]) }
        func purchase(plan: Plan) async -> Result<any InAppTransaction, ClientError> { .failure(.userCancelled) }
        func purchase(product: any InAppProduct) async -> Result<any InAppTransaction, ClientError> {
            .failure(.userCancelled)
        }
        func restorePurchases() async -> Result<JWS, ClientError> { .success(JWS("jws")!) }
        func loginUsingMagicLink(withEmail email: String, _ callback: @escaping SuccessClientCallback) {}
        func listRenewablePlans(_ callback: LibraryCallback<[Plan]>?) {}
        func renew(with request: RenewRequest, _ callback: LibraryCallback<UserAccount>?) {}
        func generateLoginQR() async throws(ClientError) -> LoginQRToken { throw .unsupported }
        func validateLoginQR(with qrToken: String, _ callback: ((String?, (any Error)?) -> Void)?) {}
    }
#endif
