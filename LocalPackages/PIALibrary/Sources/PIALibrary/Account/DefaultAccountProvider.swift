//
//  DefaultAccountProvider.swift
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
import StoreKit
import UIKit

private let log = PIALogger.logger(for: DefaultAccountProvider.self)

public final class DefaultAccountProvider: AccountProvider, ConfigurationAccess, DatabaseAccess, WebServicesAccess, InAppAccess, WebServicesConsumer {

    private let customWebServices: WebServices?

    init(webServices: WebServices? = nil) {
        customWebServices = webServices
    }

    // MARK: AccountProvider

    public var planProducts: [Plan: any InAppProduct]? {
        guard let products = accessedStore.availableProducts else {
            return nil
        }
        var map = [Plan: any InAppProduct]()
        for product in products {
            guard let plan = accessedConfiguration.plan(forProductIdentifier: product.identifier) else {
                continue
            }
            map[plan] = product
        }
        return map
    }

    public var isLoggedIn: Bool {
        guard let username = accessedDatabase.secure.username() else {
            return false
        }
        return (accessedDatabase.secure.password(for: username) != nil)
    }

    public var shouldCleanAccount: Bool {
        if self.accessedDatabase.plain.accountInfo == nil,
            self.isLoggedIn
        {
            return true
        }
        return false
    }

    public var oldToken: String? {
        guard let username = accessedDatabase.secure.username() else {
            return nil
        }
        return accessedDatabase.secure.token(for: accessedDatabase.secure.tokenKey(for: username))
    }

    public var apiToken: String? {
        webServices.apiToken
    }

    public var vpnToken: String? {
        webServices.vpnToken
    }

    public var vpnTokenUsername: String? {
        return getVpnTokenUsernameAndPassword()?.username
    }

    public var vpnTokenPassword: String? {
        return getVpnTokenUsernameAndPassword()?.password
    }

    public var publicUsername: String? {
        guard let username = accessedDatabase.secure.publicUsername() else {
            return nil
        }
        return username
    }

    public var currentUser: UserAccount? {
        get {
            guard let username = accessedDatabase.secure.username() else {
                return nil
            }
            let password = accessedDatabase.secure.password(for: username) ?? ""
            return UserAccount(
                credentials: Credentials(username: username, password: password),
                info: accessedDatabase.plain.accountInfo
            )
        }
        set {
            if let user = newValue {
                accessedDatabase.secure.setPublicUsername(user.credentials.username)
                accessedDatabase.secure.setPassword(user.credentials.password, for: user.credentials.username)
                accessedDatabase.plain.accountInfo = user.info
            } else {
                if let username = accessedDatabase.secure.username() {
                    accessedDatabase.secure.setPassword(nil, for: username)
                    accessedDatabase.secure.setUsername(nil)
                }
                accessedDatabase.secure.setPublicUsername(nil)
                accessedDatabase.plain.accountInfo = nil
            }
        }
    }

    public var currentPasswordReference: Data? {
        guard let username = accessedDatabase.secure.username() else {
            return nil
        }
        return accessedDatabase.secure.passwordReference(for: username)
    }

    private func updateUsernamePassword() {
        if let token = self.vpnToken {
            let tokenComponents = token.components(separatedBy: ":")
            if let username = tokenComponents.first,
                let password = tokenComponents.last
            {
                self.accessedDatabase.secure.setUsername(username)
                self.accessedDatabase.secure.setPassword(password, for: username)
            }
        }
    }

    @MainActor
    public func login(with receiptRequest: LoginReceiptRequest) async throws(ClientError) -> UserAccount {
        if isLoggedIn, let currentUser {
            log.debug("User is already logged in, returning current user")
            return currentUser
        }

        ServiceQualityManager.shared.iapProcessingPurchaseEvent(origin: .restore)
        do throws(ClientError) {
            try await webServices.token(receipt: receiptRequest.receipt)
        } catch {
            ServiceQualityManager.shared.iapProcessingFailureEvent(origin: .restore, error: error)
            throw error
        }
        ServiceQualityManager.shared.iapProcessingSuccessEvent(origin: .restore)

        return try await completeLogin(credentials: Credentials(username: "", password: ""))
    }

    @MainActor
    public func login(with linkToken: String) async throws(ClientError) -> UserAccount {
        if isLoggedIn, let currentUser {
            log.debug("User is already logged in, returning current user")
            return currentUser
        }

        try await webServices.migrateToken(token: linkToken)
        return try await completeLogin(credentials: Credentials(username: "", password: ""))
    }

    @MainActor
    public func login(with request: LoginRequest) async throws(ClientError) -> UserAccount {
        if isLoggedIn, let currentUser {
            log.debug("User is already logged in, returning current user")
            return currentUser
        }

        try await webServices.token(credentials: request.credentials)
        return try await completeLogin(credentials: request.credentials)
    }

    public func generateLoginQR() async throws(ClientError) -> LoginQRToken {
        try await webServices.generateLoginQR()
    }

    @MainActor
    public func validateLoginQR(with qrToken: String) async throws -> String {
        try await webServices.validateLoginQR(qrToken: qrToken)
    }

    @MainActor
    private func completeLogin(credentials: Credentials) async throws(ClientError) -> UserAccount {
        guard vpnToken != nil else {
            throw .unauthorized
        }

        updateUsernamePassword()
        let userAccount = try await updateUserAccount(credentials: credentials)
        Macros.postNotification(.PIAAccountDidLogin, [.user: userAccount])
        return userAccount
    }

    @MainActor
    private func updateUserAccount(credentials: Credentials) async throws(ClientError) -> UserAccount {
        do throws(ClientError) {
            let accountInfo = try await webServices.info()
            accessedDatabase.plain.accountInfo = accountInfo
            accessedDatabase.secure.setPublicUsername(accountInfo.username)
            return UserAccount(credentials: credentials, info: accountInfo)
        } catch {
            try? await webServices.logout()
            await cleanDatabase()
            throw error
        }
    }

    @MainActor
    @discardableResult
    public func refreshAccountInfo() async throws(ClientError) -> AccountInfo {
        guard isLoggedIn, publicUsername != nil else {
            if currentUser == nil {
                await logout()
            }
            throw .unauthorized
        }
        return try await fetchAccountInfo()
    }

    @MainActor
    public func accountInformation() async throws(ClientError) -> AccountInfo {
        guard isLoggedIn else {
            throw .unauthorized
        }
        return try await fetchAccountInfo()
    }

    @MainActor
    private func fetchAccountInfo() async throws(ClientError) -> AccountInfo {
        let accountInfo = try await webServices.info()
        accessedDatabase.plain.accountInfo = accountInfo
        Macros.postNotification(.PIAAccountDidRefresh, [.accountInfo: accountInfo])
        return accountInfo
    }

    @MainActor
    @discardableResult
    public func update(with request: UpdateAccountRequest, resetPassword reset: Bool, andPassword password: String) async throws -> AccountInfo? {
        guard let user = currentUser else {
            throw ClientError.unauthorized
        }

        let credentials = Credentials(
            username: Client.providers.accountProvider.publicUsername ?? "",
            password: password
        )

        try await webServices.update(
            credentials: credentials,
            resetPassword: reset,
            email: request.email
        )

        guard let newAccountInfo = user.info?.with(email: request.email) else {
            Macros.postNotification(.PIAAccountDidUpdate)
            return nil
        }

        accessedDatabase.plain.accountInfo = newAccountInfo
        Macros.postNotification(
            .PIAAccountDidUpdate,
            [
                .accountInfo: newAccountInfo
            ])
        return newAccountInfo
    }

    @MainActor
    public func logout() async {
        guard isLoggedIn else {
            return
        }

        try? await webServices.logout()
        await cleanDatabase()
        PIATunnelSharedState.delete()
        Macros.postNotification(.PIAAccountDidLogout)
    }

    @MainActor
    public func deleteAccount() async throws {
        guard isLoggedIn else {
            throw ClientError.unauthorized
        }

        try await webServices.deleteAccount()
    }

    @MainActor
    public func featureFlags() async throws {
        let features: [String]
        do {
            features = try await webServices.featureFlags()
        } catch {
            log.error("Failed to fetch the feature flags: \(error)")
            throw error
        }

        Client.configuration.featureFlags.configure(with: features)
    }

    #if os(iOS) || os(tvOS)
        @MainActor
        public func subscriptionInformation() async throws -> AppStoreInformation? {
            log.debug("Fetching available product keys...")
            let receipt = await accessedStore.currentSubscriptionReceipt()?.jws
            return try await webServices.subscriptionInformation(with: receipt)
        }

        public func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError> {
            log.debug("Fetching available products...")

            if let products = planProducts, !products.isEmpty {
                log.debug("Available products in cache: \(products)")
                Macros.postNotification(.__InAppDidFetchProducts, [.products: products])
                return .success(products)
            }

            log.debug("No available products in cache, requesting from store...")
            let identifiers = await accessedConfiguration.allProductIdentifiers(timeout: 10_000)  // 10s
            switch await accessedStore.fetchProducts(identifiers: identifiers) {
            case .failure(let error):
                log.error("Unable to fetch products from store: \(error)")
                return .failure(error)
            case .success(let products):
                log.debug("Available products from store: \(products)")
                if products.isEmpty {
                    log.warning("No products returned from store")
                    return .failure(.unknown)
                }
                let planProducts = self.planProducts
                if planProducts == nil {
                    log.debug("\(#function) returning empty products")
                }
                Macros.postNotification(.__InAppDidFetchProducts, [.products: planProducts ?? [:]])
                return .success(planProducts ?? [:])
            }
        }

        public func purchase(plan: Plan) async -> Result<any InAppTransaction, ClientError> {
            let products: [Plan: any InAppProduct]
            switch await listPlanProducts() {
            case .failure(.userCancelled):
                return .failure(.userCancelled)
            case .failure(let error):
                return .failure(.unknown(code: 606, message: error.localizedDescription))
            case .success(let products_):
                products = products_
            }

            guard let product = products[plan] else {
                return .failure(ClientError.productUnavailable)
            }

            return await purchase(product: product)
        }

        public func purchase(product: any InAppProduct) async -> Result<any InAppTransaction, ClientError> {
            return await accessedStore.purchase(product: product)
        }

        public func restorePurchases() async -> Result<JWS, ClientError> {
            // Syncing prompts for the Apple ID and can be slow, so only do it when the device has no receipt.
            if let jws = await accessedStore.currentSubscriptionReceipt()?.jws {
                log.debug("Restoring with the receipt on the device")
                return .success(jws)
            }

            log.debug("No receipt on the device, syncing with the App Store")
            let syncError = await accessedStore.synchronizeEntitlements()
            if let syncError {
                log.warning("Entitlements sync failed: \(syncError)")
            }

            // Success requires an actual entitlement, not just a successful sync.
            // A cached entitlement is acceptable when the sync fails (e.g. offline).
            let jws = await accessedStore.currentSubscriptionReceipt()?.jws
            if let jws {
                log.debug("Returning found JWS entitlement (count \(jws.value.count))")
                return .success(jws)
            } else {
                log.debug("No JWS entitlement found")
                return .failure(.noReceipt)
            }
        }

        @MainActor
        public func loginUsingMagicLink(withEmail email: String) async throws(ClientError) {
            try await webServices.loginLink(email: email)
        }

        @MainActor
        public func signup(with request: SignupRequest) async throws -> UserAccount {
            guard !isLoggedIn else {
                throw ClientError.unauthorized
            }

            // In theory we should only finish transactions on success, but then users get into
            // some weird state (unfinished, expired transactions), so we finish them all.
            // Finishing all transactions is fine because users can use the restore flow.
            do {
                let user = try await performSignup(with: request)
                await request.transaction?.finish()
                return user
            } catch {
                await request.transaction?.finish()
                throw error
            }
        }

        @MainActor
        private func performSignup(with request: SignupRequest) async throws -> UserAccount {
            guard let signup = await request.signup(withStore: accessedStore) else {
                throw ClientError.noReceipt
            }

            // A new IAP transaction starts processing (Kape verification path).
            ServiceQualityManager.shared.iapProcessingPurchaseEvent(origin: .signup)

            var verificationSucceeded = false
            do {
                let signupResponse = try await webServices.signup(with: signup)
                let credentials = signupResponse.buildCredentials()
                verificationSucceeded = true
                ServiceQualityManager.shared.iapProcessingSuccessEvent(origin: .signup)

                if let transaction = request.transaction {
                    accessedStore.finishTransaction(transaction, success: true)
                }

                accessedDatabase.secure.setPublicUsername(credentials.username)
                accessedDatabase.secure.setUsername(credentials.username)
                accessedDatabase.secure.setPassword(credentials.password, for: credentials.username)

                let accountInfo = try await webServices.info()
                accessedDatabase.plain.accountInfo = accountInfo
                accessedDatabase.secure.setPublicUsername(accountInfo.username)

                let user = UserAccount(credentials: credentials, info: nil)
                Macros.postNotification(.PIAAccountDidSignup, [.user: user])
                return user

            } catch let error as ClientError where error == .badReceipt {
                // If signup failed with badReceipt (HTTP 400), try login-with-receipt.
                // This handles returning users (e.g. "Duplicate purchase" from API).
                // That second attempt on the same transaction is the retry; the fallback
                // reports its outcome, so no failure event here.
                ServiceQualityManager.shared.iapProcessingRetryEvent(origin: .signup, error: error, retryCount: 1)
                return try await attemptLoginWithReceiptFallback(transaction: request.transaction, retryCount: 1)
            } catch {
                let isOffline = (error as? URLError)?.code == .notConnectedToInternet
                let reportedError: Error = isOffline ? ClientError.internetUnreachable : error

                // Report a verification failure only if success was not already reported
                // (later account-setup calls failing is not a verification failure).
                if !verificationSucceeded {
                    ServiceQualityManager.shared.iapProcessingFailureEvent(origin: .signup, error: reportedError)
                }

                throw reportedError
            }
        }

        @MainActor
        private func attemptLoginWithReceiptFallback(transaction: (any InAppTransaction)?, retryCount: Int) async throws -> UserAccount {
            let jws: JWS?
            if let transaction {
                jws = transaction.jwsRepresentation
            } else {
                jws = await accessedStore.currentSubscriptionReceipt()?.jws
            }

            guard let jws else {
                ServiceQualityManager.shared.iapProcessingFailureEvent(origin: .signup, error: ClientError.badReceipt, retryCount: retryCount)
                throw ClientError.badReceipt
            }

            do {
                try await webServices.token(receipt: jws)
            } catch {
                ServiceQualityManager.shared.iapProcessingFailureEvent(origin: .signup, error: error, retryCount: retryCount)
                throw ClientError.badReceipt
            }
            // Receipt verified via the login-with-receipt fallback.
            ServiceQualityManager.shared.iapProcessingSuccessEvent(origin: .signup, retryCount: retryCount)

            if let transaction = transaction {
                accessedStore.finishTransaction(transaction, success: true)
            }

            updateUsernamePassword()

            guard let accountInfo = try? await webServices.info() else {
                throw ClientError.badReceipt
            }

            accessedDatabase.plain.accountInfo = accountInfo
            accessedDatabase.secure.setPublicUsername(accountInfo.username)

            let credentials = Credentials(
                username: vpnTokenUsername ?? "",
                password: vpnTokenPassword ?? ""
            )
            let user = UserAccount(credentials: credentials, info: accountInfo)
            Macros.postNotification(.PIAAccountDidSignup, [.user: user])
            return user
        }

        @MainActor
        public func listRenewablePlans() async throws -> [Plan] {
            guard let info = currentUser?.info else {
                throw ClientError.unauthorized
            }

            if case .failure(let error) = await listPlanProducts() {
                throw error
            }
            guard info.isRenewable else {
                //We need to check if the plan is a trial even when the plan is not renewable, as the
                //error message should be different for each scenario
                throw info.plan == .trial ? ClientError.renewingTrial : ClientError.renewingNonRenewable
            }

            switch info.plan {
            case .trial:
                throw ClientError.renewingTrial
            case .monthly:
                return [.monthly]
            case .yearly:
                return [.yearly]
            case .other:
                throw ClientError.renewingNonRenewable
            }
        }

        @MainActor
        public func renew(with request: RenewRequest) async throws -> UserAccount {
            guard isLoggedIn, let user = currentUser else {
                throw ClientError.unauthorized
            }
            guard user.info?.isRenewable == true else {
                throw ClientError.renewingNonRenewable
            }

            return try await performRenew(with: request, user: user)
        }

        @MainActor
        private func performRenew(with request: RenewRequest, user: UserAccount) async throws -> UserAccount {
            guard let payment = await request.payment(withStore: accessedStore) else {
                throw ClientError.noReceipt
            }

            // A renewal IAP transaction starts processing (Kape verification path).
            ServiceQualityManager.shared.iapProcessingPurchaseEvent(origin: .renew)

            var verificationSucceeded = false
            do {
                try await webServices.processPayment(credentials: user.credentials, request: payment)
                verificationSucceeded = true
                ServiceQualityManager.shared.iapProcessingSuccessEvent(origin: .renew)

                if let transaction = request.transaction {
                    accessedStore.finishTransaction(transaction, success: true)
                }
                let accountInfo = try await webServices.info()
                accessedDatabase.plain.accountInfo = accountInfo

                let user = UserAccount(credentials: user.credentials, info: accountInfo)
                Macros.postNotification(.PIAAccountDidRefresh, [.user: user])
                return user
            } catch {
                if !verificationSucceeded {
                    ServiceQualityManager.shared.iapProcessingFailureEvent(origin: .renew, error: error)
                }
                throw error
            }
        }

        /**
         Remove all data from the plain and secure internal database
         */
        @MainActor
        public func cleanDatabase() async {
            if let username = accessedDatabase.secure.username() {
                accessedDatabase.secure.setPassword(nil, for: username)
                accessedDatabase.secure.setUsername(nil)
                accessedDatabase.secure.clear(for: username)
            }
            accessedDatabase.secure.removeDIPTokens()
            accessedDatabase.secure.setPublicUsername(nil)
            accessedDatabase.plain.accountInfo = nil
            accessedDatabase.plain.visibleTiles = AvailableTiles.defaultTiles()
            accessedDatabase.plain.orderedTiles = AvailableTiles.defaultTiles()
            accessedDatabase.plain.historicalServers = []
            accessedDatabase.plain.reset()

            await webServices.clearTokens()
        }

    #endif

    // MARK: WebServicesConsumer

    var webServices: WebServices {
        return customWebServices ?? accessedWebServices
    }

    // MARK: Private

    /// :nodoc:
    func getVpnTokenUsernameAndPassword() -> (username: String, password: String)? {
        let token = Client.providers.accountProvider.vpnToken
        guard let unwrappedToken = token else {
            return nil
        }

        let tokenComponents = unwrappedToken.components(separatedBy: ":")
        guard tokenComponents.count == 2 else {
            return nil
        }

        guard let username = tokenComponents.first,
            let password = tokenComponents.last
        else {
            return nil
        }

        return (username, password)
    }
}
