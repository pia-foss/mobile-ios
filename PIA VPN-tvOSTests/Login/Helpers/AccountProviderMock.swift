//
//  AccountProviderMock.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 12/12/23.
//  Copyright © 2023 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIABase
import PIALibrary
import StoreKit

@testable import PIA_VPN_tvOS

final class AccountProviderMock: AccountProvider {
    var planProducts: [Plan: any InAppProduct]?
    var shouldCleanAccount: Bool = true
    var isLoggedIn: Bool = true
    var currentUser: UserAccount?
    var oldToken: String?
    var apiToken: String?
    var vpnToken: String?
    var vpnTokenUsername: String?
    var vpnTokenPassword: String?
    var publicUsername: String?
    var currentPasswordReference: Data?

    private let userResult: UserAccount?
    private let errorResult: Error?
    private let appStoreInformationResult: AppStoreInformation?

    private(set) var logoutCalledAttempt = 0
    private(set) var loginWithTokenCalledAttempt = 0
    private(set) var loginRequests: [LoginRequest] = []
    private(set) var loginReceiptRequests: [LoginReceiptRequest] = []
    private(set) var signupRequests: [SignupRequest] = []
    private(set) var subscriptionInformationCalledAttempt = 0
    private(set) var accountInformationCalledAttempt = 0
    var accountInformationResult: AccountInfo?
    var accountInformationError: ClientError?
    var listPlanProductsResult: Result<[Plan: any InAppProduct], StoreKitError> = .success([:])
    private(set) var purchasedPlans: [Plan] = []
    var purchaseResult: Result<any InAppTransaction, ClientError> = .failure(.userCancelled)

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

    init(userResult: UserAccount?, errorResult: Error?, appStoreInformationResult: AppStoreInformation? = nil) {
        self.userResult = userResult
        self.errorResult = errorResult
        self.appStoreInformationResult = appStoreInformationResult
    }

    private func loginResult() throws(ClientError) -> UserAccount {
        if let clientError = errorResult as? ClientError {
            throw clientError
        }
        guard let userResult else {
            throw .unexpectedReply
        }
        return userResult
    }

    func login(with request: LoginRequest) async throws(ClientError) -> UserAccount {
        loginRequests.append(request)
        return try loginResult()
    }

    func login(with linkToken: String) async throws(ClientError) -> UserAccount {
        loginWithTokenCalledAttempt += 1
        return try loginResult()
    }

    func login(with receiptRequest: LoginReceiptRequest) async throws(ClientError) -> UserAccount {
        loginReceiptRequests.append(receiptRequest)
        return try loginResult()
    }

    func signup(with request: SignupRequest) async throws -> UserAccount {
        signupRequests.append(request)
        if let errorResult {
            throw errorResult
        }
        guard let userResult else {
            throw ClientError.unexpectedReply
        }
        return userResult
    }

    func subscriptionInformation() async throws -> AppStoreInformation? {
        subscriptionInformationCalledAttempt += 1
        if let errorResult {
            throw errorResult
        }
        return appStoreInformationResult
    }

    func refreshAccountInfo() async throws(ClientError) -> AccountInfo {
        throw .unsupported
    }

    func accountInformation() async throws(ClientError) -> AccountInfo {
        accountInformationCalledAttempt += 1
        if let accountInformationError {
            throw accountInformationError
        }
        return accountInformationResult ?? AccountInfo.makeStub()
    }

    func update(with request: UpdateAccountRequest, resetPassword reset: Bool, andPassword password: String) async throws -> AccountInfo? { nil }
    func logout() async {
        logoutCalledAttempt += 1
    }
    func deleteAccount() async throws {}
    func cleanDatabase() async {}
    func featureFlags() async throws {}
    func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError> {
        listPlanProductsResult
    }
    func purchase(plan: Plan) async -> Result<any InAppTransaction, ClientError> {
        purchasedPlans.append(plan)
        return purchaseResult
    }
    func purchase(product: any InAppProduct) async -> Result<any InAppTransaction, ClientError> {
        .failure(.userCancelled)
    }
    func restorePurchases() async -> Result<JWS, ClientError> { .success(JWS("jws")!) }
    func loginUsingMagicLink(withEmail email: String) async throws(ClientError) {}
    func listRenewablePlans() async throws -> [Plan] { [] }
    func renew(with request: RenewRequest) async throws -> UserAccount { throw ClientError.unsupported }

    var generateLoginQRResult: Result<LoginQRToken, ClientError> = .failure(.unsupported)

    func generateLoginQR() async throws(ClientError) -> LoginQRToken {
        try generateLoginQRResult.get()
    }

    func validateLoginQR(with qrToken: String) async throws -> String {
        if let errorResult {
            throw errorResult
        }
        guard let apiToken else {
            throw ClientError.unexpectedReply
        }
        return apiToken
    }
}
