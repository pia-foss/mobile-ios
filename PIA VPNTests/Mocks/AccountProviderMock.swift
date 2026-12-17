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
        func logout() async {
            logoutCalled = true
            logoutCalledAttempt += 1
        }

        func login(with linkToken: String) async throws(ClientError) -> UserAccount {
            loginWithTokenCalledAttempt += 1
            throw .unsupported
        }

        private(set) var accountInformationCalledAttempt = 0
        var accountInformationResult: AccountInfo?
        var accountInformationError: ClientError?
        func accountInformation() async throws(ClientError) -> AccountInfo {
            accountInformationCalledAttempt += 1
            if let accountInformationError { throw accountInformationError }
            guard let accountInformationResult else { throw .malformedResponseData }
            return accountInformationResult
        }

        var planProducts: [Plan: InAppProduct]?
        var shouldCleanAccount: Bool = true
        var oldToken: String?
        var apiToken: String?
        var vpnToken: String?
        var vpnTokenUsername: String?
        var vpnTokenPassword: String?
        var currentPasswordReference: Data?

        func login(with request: LoginRequest) async throws(ClientError) -> UserAccount { throw .unsupported }
        /// What `signup` returns; while `nil` it never returns, leaving the progress screen up.
        var signupResult: Result<UserAccount, Error>?
        func signup(with request: SignupRequest) async throws -> UserAccount {
            guard let signupResult else {
                try await Task.sleep(nanoseconds: .max)
                throw CancellationError()
            }
            return try signupResult.get()
        }
        func subscriptionInformation() async throws -> AppStoreInformation? { nil }
        func login(with receiptRequest: LoginReceiptRequest) async throws(ClientError) -> UserAccount { throw .unsupported }
        func refreshAccountInfo() async throws(ClientError) -> AccountInfo { throw .unsupported }
        func update(with request: UpdateAccountRequest, resetPassword reset: Bool, andPassword password: String) async throws -> AccountInfo? { nil }
        func deleteAccount() async throws {}
        func cleanDatabase() async {}
        func featureFlags() async throws {}
        func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError> { .success([:]) }
        func purchase(plan: Plan) async -> Result<any InAppTransaction, ClientError> { .failure(.userCancelled) }
        func purchase(product: any InAppProduct) async -> Result<any InAppTransaction, ClientError> {
            .failure(.userCancelled)
        }
        func restorePurchases() async -> Result<JWS, ClientError> { .success(JWS("jws")!) }
        func loginUsingMagicLink(withEmail email: String) async throws(ClientError) {}
        func listRenewablePlans() async throws -> [Plan] { [] }
        func renew(with request: RenewRequest) async throws -> UserAccount { throw ClientError.unsupported }
        func generateLoginQR() async throws(ClientError) -> LoginQRToken { throw .unsupported }
        func validateLoginQR(with qrToken: String) async throws -> String { throw ClientError.unsupported }
    }
#endif
