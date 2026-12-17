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

/// Simulates account-related operations
public final class MockAccountProvider: AccountProvider, WebServicesConsumer, @unchecked Sendable {

    /// Mocks the outcome of a sign-up operation.
    ///
    /// - Seealso: `AccountProvider.signup(...)`
    public enum SignupOutcome {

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
    public enum RedeemOutcome {

        /// Redeem succeeded.
        case success

        /// Redeem code is invalid.
        case invalid

        /// Redeem code already claimed.
        case claimed
    }

    /// Fakes authentication outcome.
    public var mockIsUnauthorized = false

    /// Fakes can invite.
    public var mockCanInvite = false

    /// Fakes sign-up outcome.
    public var mockSignupOutcome: SignupOutcome = .success

    /// Fakes redeem outcome.
    public var mockRedeemOutcome: RedeemOutcome = .success

    /// Fakes `AccountInfo.email`.
    public var mockEmail: String = "mock@email.com"

    /// Fakes `AccountInfo.product_id`.
    public var mockProductId: String = "com.privateinternetaccess.subscription.1month"

    /// Fakes `AccountInfo.plan`.
    public var mockPlan: Plan = .monthly

    /// Fakes `AccountInfo.isRenewable`.
    public var mockIsRenewable: Bool = false

    /// Fakes `AccountInfo.isRecurring`.
    public var mockIsRecurring: Bool = true

    /// Fakes `AccountInfo.expirationDate`.
    public var mockExpirationDate: Date = Date().addingTimeInterval(7 * 24 * 60 * 60)

    /// Fakes `AccountInfo.shouldPresentExpirationAlert`.
    public var mockIsExpiring: Bool = false

    let webServices: WebServices

    private let delegate: AccountProvider

    /// :nodoc:
    public init() {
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
    public var planProducts: [Plan: any InAppProduct]? {
        return delegate.planProducts
    }

    /// :nodoc:
    public var shouldCleanAccount: Bool {
        return false
    }

    /// :nodoc:
    public var isLoggedIn: Bool {
        return delegate.isLoggedIn
    }

    public var oldToken: String? {
        return "TOKEN"
    }

    public var vpnToken: String? {
        return "TOKEN"
    }

    public var apiToken: String? {
        return "TOKEN"
    }

    public var vpnTokenUsername: String? {
        return "USERNAME"
    }

    public var vpnTokenPassword: String? {
        return "PASSWORD"
    }

    public var publicUsername: String? {
        return "p0000000"
    }

    public var currentPasswordReference: Data? {
        return nil
    }

    /// :nodoc:
    public var currentUser: UserAccount? {
        get {
            return delegate.currentUser
        }
        set {
            delegate.currentUser = newValue
        }
    }

    @MainActor
    public func login(with request: LoginRequest) async throws(ClientError) -> UserAccount {
        guard !mockIsUnauthorized else {
            throw .unauthorized
        }
        return try await delegate.login(with: request)
    }

    @MainActor
    public func login(with receiptRequest: LoginReceiptRequest) async throws(ClientError) -> UserAccount {
        guard !mockIsUnauthorized else {
            throw .unauthorized
        }
        return try await delegate.login(with: receiptRequest)
    }

    @MainActor
    public func login(with token: String) async throws(ClientError) -> UserAccount {
        guard !mockIsUnauthorized else {
            throw .unauthorized
        }
        return try await delegate.login(with: "12345")
    }

    /// :nodoc:
    @MainActor
    @discardableResult
    public func refreshAccountInfo() async throws(ClientError) -> AccountInfo {
        guard !mockIsUnauthorized else {
            throw .unauthorized
        }
        return try await delegate.refreshAccountInfo()
    }

    /// :nodoc:
    @MainActor
    public func accountInformation() async throws(ClientError) -> AccountInfo {
        guard !mockIsUnauthorized else {
            throw .unauthorized
        }
        return try await delegate.accountInformation()
    }

    /// :nodoc:
    @MainActor
    @discardableResult
    public func update(with request: UpdateAccountRequest, resetPassword reset: Bool, andPassword password: String) async throws -> AccountInfo? {
        try await delegate.update(with: request, resetPassword: reset, andPassword: password)
    }

    /// :nodoc:
    @MainActor
    public func logout() async {
        await delegate.logout()
    }

    /// :nodoc:
    @MainActor
    public func deleteAccount() async throws {
        try await delegate.deleteAccount()
    }

    /// :nodoc:
    @MainActor
    public func cleanDatabase() async {
        await delegate.cleanDatabase()
    }

    #if os(iOS) || os(tvOS)
        /// :nodoc:
        public func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError> {
            return await delegate.listPlanProducts()
        }

        /// :nodoc:
        public func purchase(plan: Plan) async -> Result<any InAppTransaction, ClientError> {
            return await delegate.purchase(plan: plan)
        }

        /// :nodoc:
        public func purchase(product: any InAppProduct) async -> Result<any InAppTransaction, ClientError> {
            return await delegate.purchase(product: product)
        }

        /// :nodoc:
        public func restorePurchases() async -> Result<JWS, ClientError> {
            return await delegate.restorePurchases()
        }

        @MainActor
        public func loginUsingMagicLink(withEmail email: String) async throws(ClientError) {
            try await delegate.loginUsingMagicLink(withEmail: email)
        }

        /// :nodoc:
        @MainActor
        public func subscriptionInformation() async throws -> AppStoreInformation? {
            try await delegate.subscriptionInformation()
        }

        /// :nodoc:
        @MainActor
        public func signup(with request: SignupRequest) async throws -> UserAccount {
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
        public func listRenewablePlans() async throws -> [Plan] {
            try await delegate.listRenewablePlans()
        }

        /// :nodoc:
        @MainActor
        public func renew(with request: RenewRequest) async throws -> UserAccount {
            mockExpirationDate += 30 * 24 * 60 * 60  // 1 month
            return try await delegate.renew(with: request)
        }
    #endif

    @MainActor
    public func featureFlags() async throws {}

    public var generateLoginQRResult: Result<LoginQRToken, ClientError> = .failure(.unsupported)

    public func generateLoginQR() async throws(ClientError) -> LoginQRToken {
        try generateLoginQRResult.get()
    }

    /// Fakes the outcome of `validateLoginQR(with:)`.
    public var validateLoginQRResult: Result<String, ClientError> = .failure(.unsupported)

    @MainActor
    public func validateLoginQR(with qrToken: String) async throws -> String {
        try validateLoginQRResult.get()
    }
}
