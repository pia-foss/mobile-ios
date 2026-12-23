//
//  MockAccountProvider.swift
//  PIALibrary
//
//  Created by Davide De Rosa on 12/17/17.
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
import StoreKit

@testable import PIALibrary

/// Simulates account-related operations
final class MockAccountProvider: AccountProvider, WebServicesConsumer, @unchecked Sendable {

    /// Mocks the outcome of a sign-up operation.
    ///
    /// - Seealso: `AccountProvider.signup(...)`
    enum SignupOutcome {

        /// Sign-up succeeded.
        case success

        /// Sign-up failed.
        case failure

        /// Sign-up failed due to missing Internet connectivity.
        case internetUnreachable
    }

    /// Mocks the outcome of a redeem operation.
    ///
    /// - Seealso: `AccountProvider.redeem(...)`
    enum RedeemOutcome {

        /// Redeem succeeded.
        case success

        /// Redeem code is invalid.
        case invalid

        /// Redeem code already claimed.
        case claimed
    }

    /// Fakes authentication outcome.
    var mockIsUnauthorized = false

    /// Fakes can invite.
    var mockCanInvite = false

    /// Fakes sign-up outcome.
    var mockSignupOutcome: SignupOutcome = .success

    /// Fakes redeem outcome.
    var mockRedeemOutcome: RedeemOutcome = .success

    /// Fakes `AccountInfo.email`.
    var mockEmail: String = "mock@email.com"

    /// Fakes `AccountInfo.product_id`.
    var mockProductId: String = "com.privateinternetaccess.subscription.1month"

    /// Fakes `AccountInfo.plan`.
    var mockPlan: Plan = .monthly

    /// Fakes `AccountInfo.isRenewable`.
    var mockIsRenewable: Bool = false

    /// Fakes `AccountInfo.isRecurring`.
    var mockIsRecurring: Bool = true

    /// Fakes `AccountInfo.expirationDate`.
    var mockExpirationDate: Date = Date().addingTimeInterval(7 * 24 * 60 * 60)

    /// Fakes `AccountInfo.shouldPresentExpirationAlert`.
    var mockIsExpiring: Bool = false

    let webServices: WebServices

    private let delegate: AccountProvider

    /// :nodoc:
    init() {
        let webServices = MockWebServices()
        self.webServices = webServices
        delegate = DefaultAccountProvider(webServices: webServices)

        webServices.credentials = {
            return Credentials(
                username: "p0000000",
                password: "BogusPassword"
            )
        }
        webServices.accountInfo = {
            return AccountInfo(
                email: self.mockEmail,
                username: "p0000000",
                plan: self.mockPlan,
                productId: self.mockProductId,
                isRenewable: self.mockIsRenewable,
                isRecurring: self.mockIsRecurring,
                expirationDate: self.mockExpirationDate,
                canInvite: self.mockCanInvite,
                shouldPresentExpirationAlert: self.mockIsExpiring,
                renewUrl: nil
            )
        }
        webServices.appstoreInformationEligible = {
            return AppStoreInformation(
                products: [
                    PIAProduct(
                        identifier: "com.product.monthly",
                        plan: .monthly,
                        price: "3.99",
                        legacy: false)
                ],
            )
        }
        webServices.appstoreInformationEligibleButDisabledFromBackend = {
            return AppStoreInformation(
                products: [
                    PIAProduct(
                        identifier: "com.product.monthly",
                        plan: .monthly,
                        price: "3.99",
                        legacy: false)
                ],
            )
        }
        webServices.appstoreInformationNotEligible = {
            return AppStoreInformation(
                products: [
                    PIAProduct(
                        identifier: "com.product.monthly",
                        plan: .monthly,
                        price: "3.99",
                        legacy: false)
                ],
            )
        }
    }

    // MARK: AccountProvider

    /// :nodoc:
    var planProducts: [Plan: any InAppProduct]? {
        return delegate.planProducts
    }

    /// :nodoc:
    var shouldCleanAccount: Bool {
        return false
    }

    /// :nodoc:
    var isLoggedIn: Bool {
        return delegate.isLoggedIn
    }

    var oldToken: String? {
        return "TOKEN"
    }

    var vpnToken: String? {
        return "TOKEN"
    }

    var apiToken: String? {
        return "TOKEN"
    }

    var vpnTokenUsername: String? {
        return "USERNAME"
    }

    var vpnTokenPassword: String? {
        return "PASSWORD"
    }

    var publicUsername: String? {
        return "p0000000"
    }

    var currentPasswordReference: Data? {
        return nil
    }

    /// :nodoc:
    var currentUser: UserAccount? {
        get {
            return delegate.currentUser
        }
        set {
            delegate.currentUser = newValue
        }
    }

    @MainActor
    func login(with request: LoginRequest) async throws(ClientError) -> UserAccount {
        guard !mockIsUnauthorized else {
            throw .unauthorized
        }
        return try await delegate.login(with: request)
    }

    @MainActor
    func login(with receiptRequest: LoginReceiptRequest) async throws(ClientError) -> UserAccount {
        guard !mockIsUnauthorized else {
            throw .unauthorized
        }
        return try await delegate.login(with: receiptRequest)
    }

    @MainActor
    func login(with token: String) async throws(ClientError) -> UserAccount {
        guard !mockIsUnauthorized else {
            throw .unauthorized
        }
        return try await delegate.login(with: "12345")
    }

    /// :nodoc:
    @MainActor
    @discardableResult
    func refreshAccountInfo() async throws(ClientError) -> AccountInfo {
        guard !mockIsUnauthorized else {
            throw .unauthorized
        }
        return try await delegate.refreshAccountInfo()
    }

    /// :nodoc:
    @MainActor
    func accountInformation() async throws(ClientError) -> AccountInfo {
        guard !mockIsUnauthorized else {
            throw .unauthorized
        }
        return try await delegate.accountInformation()
    }

    /// :nodoc:
    @MainActor
    @discardableResult
    func update(with request: UpdateAccountRequest, resetPassword reset: Bool, andPassword password: String) async throws -> AccountInfo? {
        try await delegate.update(with: request, resetPassword: reset, andPassword: password)
    }

    /// :nodoc:
    @MainActor
    func logout() async {
        await delegate.logout()
    }

    /// :nodoc:
    @MainActor
    func deleteAccount() async throws {
        try await delegate.deleteAccount()
    }

    /// :nodoc:
    @MainActor
    func cleanDatabase() async {
        await delegate.cleanDatabase()
    }

    #if os(iOS) || os(tvOS)
        /// :nodoc:
        func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError> {
            return await delegate.listPlanProducts()
        }

        /// :nodoc:
        func purchase(plan: Plan) async -> Result<any InAppTransaction, ClientError> {
            return await delegate.purchase(plan: plan)
        }

        /// :nodoc:
        func purchase(product: any InAppProduct) async -> Result<any InAppTransaction, ClientError> {
            return await delegate.purchase(product: product)
        }

        /// :nodoc:
        func restorePurchases() async -> Result<JWS, ClientError> {
            return await delegate.restorePurchases()
        }

        @MainActor
        func loginUsingMagicLink(withEmail email: String) async throws(ClientError) {
            try await delegate.loginUsingMagicLink(withEmail: email)
        }

        /// :nodoc:
        @MainActor
        func subscriptionInformation() async throws -> AppStoreInformation? {
            try await delegate.subscriptionInformation()
        }

        /// :nodoc:
        @MainActor
        func signup(with request: SignupRequest) async throws -> UserAccount {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            switch mockSignupOutcome {
            case .success:
                return try await delegate.signup(with: request)

            case .failure:
                throw ClientError.unexpectedReply

            case .internetUnreachable:
                throw ClientError.internetUnreachable
            }
        }

        /// :nodoc:
        @MainActor
        func listRenewablePlans() async throws -> [Plan] {
            try await delegate.listRenewablePlans()
        }

        /// :nodoc:
        @MainActor
        func renew(with request: RenewRequest) async throws -> UserAccount {
            mockExpirationDate += 30 * 24 * 60 * 60  // 1 month
            return try await delegate.renew(with: request)
        }
    #endif

    @MainActor
    func featureFlags() async throws {}

    var fetchLoginQRResult: Result<LoginQRToken, ClientError> = .failure(.unsupported)

    func fetchLoginQR() async throws(ClientError) -> LoginQRToken {
        try fetchLoginQRResult.get()
    }

    /// Fakes the outcome of `validateLoginQR(with:)`.
    var validateLoginQRResult: Result<String, ClientError> = .failure(.unsupported)

    @MainActor
    func validateLoginQR(with qrToken: String) async throws -> String {
        try validateLoginQRResult.get()
    }
}
