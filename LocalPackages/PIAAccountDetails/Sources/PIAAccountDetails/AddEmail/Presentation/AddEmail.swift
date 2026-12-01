//
//  AddEmail.swift
//  PIAAccountDetails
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
import PIALibrary

/// Asks a logged-in account with no email to set one, then shows its credentials. The screen can't
/// be dismissed until the email step is over.
public enum AddEmail {}

extension AddEmail {

    /// Where the screen was opened from, which decides what happens around setting the email.
    public enum Origin: Equatable, Sendable {
        /// The Dashboard found a logged-in account with no email. Setting it resets the password,
        /// and the person can log out instead.
        case dashboard
        /// Straight after a purchase. The credentials from sign-up are shown afterwards, and a
        /// failed update doesn't stop the person: the Dashboard asks for the email again later.
        case purchase
    }

    /// The account's username and password.
    public struct Credentials: Equatable, Sendable {
        public var username: String
        public var password: String

        public init(username: String, password: String) {
            self.username = username
            self.password = password
        }
    }

    public enum Step: Equatable, Sendable {
        case form
        /// Shows the credentials. `email` is the one they were sent to, `nil` when the email could
        /// not be set and the purchase flow carried on without it.
        case done(email: String?, credentials: Credentials)
    }

    public enum Alert: Hashable, Identifiable, Sendable {
        case updateFailed

        public var id: Self { self }
    }

    public struct State: Equatable {
        public var origin: Origin
        public var email: String
        public var emailError: Validator.EmailValidationError?
        /// Asked once per screen, then remembered for later submits.
        public var hasConsented: Bool
        /// The consent screen is up, asking to agree to the data collection before the email is sent.
        public var isAskingConsent: Bool
        public var isSubmitting: Bool
        public var isLoggingOut: Bool
        public var alert: Alert?
        public var step: Step

        public var isAfterPurchase: Bool { origin == .purchase }

        /// Only from the Dashboard: right after a purchase there is nothing else to log in to.
        public var canLogOut: Bool { origin == .dashboard }

        public init(
            origin: Origin = .dashboard,
            email: String = "",
            emailError: Validator.EmailValidationError? = nil,
            hasConsented: Bool = false,
            isAskingConsent: Bool = false,
            isSubmitting: Bool = false,
            isLoggingOut: Bool = false,
            alert: Alert? = nil,
            step: Step = .form
        ) {
            self.origin = origin
            self.email = email
            self.emailError = emailError
            self.hasConsented = hasConsented
            self.isAskingConsent = isAskingConsent
            self.isSubmitting = isSubmitting
            self.isLoggingOut = isLoggingOut
            self.alert = alert
            self.step = step
        }
    }

    public enum Action: Equatable {
        case emailChanged(String)
        case submitTapped
        case consentAccepted
        /// Closed, or swiped away, without agreeing.
        case consentRejected
        /// The consent screen is gone, whichever way it was closed.
        case consentDismissed
        case alertDismissed
        /// Sign in with Apple finished; `nil` when Apple shared no email.
        case appleIDAuthorized(email: String?)
        case appleIDEmailResolved(String?)
        /// `credentials` is `nil` when there are none to show.
        case updateSucceeded(email: String, credentials: Credentials?)
        case updateFailed
        /// After a purchase, the failure alert was dismissed and the flow carries on without an email.
        case continuedAfterFailure(credentials: Credentials?)
        case closeTapped
        case logoutTapped
        case logoutFinished(succeeded: Bool)
    }

    /// Everything the screen asks its host to do.
    public enum Output: Equatable, Sendable {
        /// The email step is over and the credentials, if any, were seen.
        case finished
        /// The person logged out instead of setting an email.
        case loggedOut
    }

    public struct Dependencies: Sendable {
        /// Sets the account email. `false` when the update failed.
        public var updateEmail: @MainActor (String) async -> Bool
        /// The credentials to show once the email step is over; `nil` skips that step.
        public var credentials: @MainActor () -> Credentials?
        /// The email the last Sign in with Apple shared, for when Apple doesn't share it again.
        public var storedAppleIDEmail: @MainActor () -> String?
        public var storeAppleIDEmail: @MainActor (String) -> Void
        /// Forgets the generated password once it has been shown.
        public var clearTemporaryPassword: @MainActor () -> Void
        public var logout: @MainActor () async -> Bool
        public var emit: @MainActor (Output) -> Void

        public init(
            updateEmail: @MainActor @escaping (String) async -> Bool,
            credentials: @MainActor @escaping () -> Credentials?,
            storedAppleIDEmail: @MainActor @escaping () -> String?,
            storeAppleIDEmail: @MainActor @escaping (String) -> Void,
            clearTemporaryPassword: @MainActor @escaping () -> Void,
            logout: @MainActor @escaping () async -> Bool,
            emit: @MainActor @escaping (Output) -> Void
        ) {
            self.updateEmail = updateEmail
            self.credentials = credentials
            self.storedAppleIDEmail = storedAppleIDEmail
            self.storeAppleIDEmail = storeAppleIDEmail
            self.clearTemporaryPassword = clearTemporaryPassword
            self.logout = logout
            self.emit = emit
        }
    }
}
