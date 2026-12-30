//
//  AccountProvider.swift
//  PIALibrary
//
//  Created by Davide De Rosa on 9/30/17.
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

/// Business interface related to user account.
public protocol AccountProvider: AnyObject {

    /// The in-app products required to purchase a `Plan`.
    var planProducts: [Plan: any InAppProduct]? { get }

    /// Returns `true` if accountInfo is nil and loggedIn true.
    var shouldCleanAccount: Bool { get }

    /// Returns `true` if currently logged in, `false` otherwise.
    var isLoggedIn: Bool { get }

    /// The user account currently logged in, or `nil` if logged out.
    var currentUser: UserAccount? { get set }

    /// The old auth token
    var oldToken: String? { get }

    /// The token to use for api authentication.
    var apiToken: String? { get }

    /// The token to use for protocol authentication.
    var vpnToken: String? { get }

    /// The username extracted from the vpn token
    var vpnTokenUsername: String? { get }

    /// The password extracted from the vpn token
    var vpnTokenPassword: String? { get }

    /// The public username to be displayed in the views.
    var publicUsername: String? { get }

    /// The password reference object associated with the currentUser, or `nil` if logged out.
    var currentPasswordReference: Data? { get }

    /**
     Logs into system. The `isLoggedIn` variable becomes `true` on success.

     - Precondition: `isLoggedIn` is `false`.
     - Postcondition:
         - Sets `currentUser` on success.
         - Posts `Notification.Name.PIAAccountDidLogin` on success.
     - Parameter request: The login request.
     - Returns: The logged-in `UserAccount`.
     */
    @MainActor
    func login(with request: LoginRequest) async throws(ClientError) -> UserAccount

    /**
     Logs into system using the purchase receipt. The `isLoggedIn` variable becomes `true` on success.

     - Precondition: `isLoggedIn` is `false`.
     - Postcondition:
        - Sets `currentUser` on success.
        - Posts `Notification.Name.PIAAccountDidLogin` on success.
     - Parameter receiptRequest: The login receipt request.
     - Returns: The logged-in `UserAccount`.
     */
    @MainActor
    func login(with receiptRequest: LoginReceiptRequest) async throws(ClientError) -> UserAccount

    /**
    Logs into system using the login link token directly. The `isLoggedIn` variable becomes `true` on success.

    - Precondition: `isLoggedIn` is `false`.
    - Postcondition:
       - Sets `currentUser` on success.
       - Posts `Notification.Name.PIAAccountDidLogin` on success.
    - Parameter linkToken: A valid token.
    - Returns: The logged-in `UserAccount`.
    */
    @MainActor
    func login(with linkToken: String) async throws(ClientError) -> UserAccount

    /**
    Fetches a new QR login token for this device to show as a QR code.

    - Precondition: `isLoggedIn` is `false`.
    - Returns: The token and its expiry date.
    */
    func fetchLoginQR() async throws(ClientError) -> LoginQRToken

    /**
    Validates the QR token and generates a new API token.

    - Precondition: `isLoggedIn` is `false`.
    - Parameter qrToken: A valid qr token.
    - Returns: The API token.
    */
    @MainActor
    func validateLoginQR(with qrToken: String) async throws -> String

    /**
     Refreshes information associated with the account currently logged in.

     Throws `ClientError.unauthorized` when no account is logged in, or when its public username is missing.

     - Precondition: `isLoggedIn` is `true`.
     - Postcondition:
         - Posts `Notification.Name.PIAAccountDidRefresh` on success.
     - Returns: The refreshed `AccountInfo`.
     */
    @MainActor
    @discardableResult
    func refreshAccountInfo() async throws(ClientError) -> AccountInfo

    /**
     Retrieves information associated with the account currently logged in.

     - Precondition: `isLoggedIn` is `true`.
     - Postcondition:
     - Posts `Notification.Name.PIAAccountDidRefresh` on success.
     - Returns: The refreshed `AccountInfo`.
     */
    @MainActor
    func accountInformation() async throws(ClientError) -> AccountInfo

    /**
     Updates the account currently logged in.

     - Precondition: `isLoggedIn` is `true`.
     - Postcondition:
         - Posts `Notification.Name.PIAAccountDidUpdate` on success.
     - Parameter request: The account update request.
     - Parameter resetPassword: Boolean to reset the password after update the account.
     - Parameter password: The credentials to perform the operation.
     - Returns: The updated `AccountInfo`, or `nil` when the account had no stored info.
     */
    @MainActor
    @discardableResult
    func update(with request: UpdateAccountRequest, resetPassword reset: Bool, andPassword password: String) async throws -> AccountInfo?

    /**
     Logs out of the system.

     - Precondition: `isLoggedIn` is `true`.
     - Postcondition:
         - Unsets `currentUser`.
         - Posts `Notification.Name.PIAAccountDidLogout`.
     */
    @MainActor
    func logout() async

    /**
     Deletes the user from PIA servers.

     - Precondition: `isLoggedIn` is `true`.
     */
    @MainActor
    func deleteAccount() async throws

    /**
     Remove all data from the plain and secure internal database
     */
    @MainActor
    func cleanDatabase() async

    /**
     Fetches the enabled features and applies them to `Client.configuration.featureFlags`.
     */
    @MainActor
    func featureFlags() async throws

    #if os(iOS) || os(tvOS)
        /// Lists the available plans with their corresponding product to purchase in order to get them.
        ///
        /// - Returns: Map of `Plan`s with the associated `InAppProduct` to purchase.
        func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError>

        /// Purchases a subscription plan and save purchase to history.
        ///
        /// - Parameter plan: The plan to purchase.
        /// - Returns: `InAppTransaction` for subsequent sign-up.
        func purchase(plan: Plan) async -> Result<any InAppTransaction, ClientError>

        /// Purchase a product and save purchase to history.
        ///
        /// - Parameter product: The product (StoreKit) to purchase.
        /// - Returns: Result with `InAppTransaction` for subsequent sign-up.
        func purchase(product: any InAppProduct) async -> Result<any InAppTransaction, ClientError>

        /// Restores the purchase history, possibly recovering from corruption.
        /// It syncs with the App Store to get latest data.
        func restorePurchases() async -> Result<JWS, ClientError>

        /**
        Send a login link to the email provided as parameter.

        - Parameter email: The associated email to the account where the magic link is sent.
        */
        @MainActor
        func loginUsingMagicLink(withEmail email: String) async throws(ClientError)

        /**
         Signs up with current purchase history.

         - Precondition: `isLoggedIn` is `false`.
         - Postcondition:
             - Sets `currentUser` on success.
             - Posts `Notification.Name.PIAAccountDidSignup` on success.
         - Parameter request: The signup request.
         - Returns: The newly created `UserAccount`.
         */
        @MainActor
        func signup(with request: SignupRequest) async throws -> UserAccount

        /**
         Lists plans available for renewal.

         - Precondition: `currentUser` has a renewable plan.
         - Returns: The plans available for renewal.
         */
        @MainActor
        func listRenewablePlans() async throws -> [Plan]

        /**
         Lists plans available from the AppStore and information about the purchase.

         - Returns: The available products and the trial status, or `nil` when the server returned none.
         */
        @MainActor
        func subscriptionInformation() async throws -> AppStoreInformation?

        /**
         Renews expiring plan with current purchase history.

         - Precondition: `currentUser` has a renewable plan.
         - Postcondition:
             - Posts `Notification.Name.PIAAccountDidRefresh` on success if also able to refresh the account info.
         - Parameter request: The renew request.
         - Returns: The updated `UserAccount`.
         - Seealso: `UserAccount.isRenewable`.
         */
        @MainActor
        func renew(with request: RenewRequest) async throws -> UserAccount
    #endif
}
