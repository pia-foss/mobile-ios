//
//  AddEmailStoreTests.swift
//  PIAAccountDetailsTests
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

import CoreArchitecture
import Foundation
import PIALibrary
import Testing

@testable import PIAAccountDetails

@MainActor
struct AddEmailStoreTests {

    private let spy = AddEmailDependencySpy()

    private func makeStore(
        state: AddEmail.State = AddEmail.State()
    ) -> TestStore<AddEmail.State, AddEmail.Action> {
        TestStore(
            initial: state,
            reduce: AddEmail.Reducer(dependencies: spy.makeDependencies()).reduce
        )
    }

    // MARK: Validation

    @Test(
        "An invalid email is flagged and not sent",
        arguments: [
            ("", Validator.EmailValidationError.emailIsEmpty),
            ("   ", .emailIsEmpty),
            ("foo@", .emailIsInvalid)
        ])
    func invalidEmail(email: String, error: Validator.EmailValidationError) async {
        let sut = makeStore(state: .init(email: email, hasConsented: true))

        sut.send(.submitTapped)
        await sut.finish()

        #expect(sut.state.emailError == error)
        #expect(!sut.state.isSubmitting)
        #expect(spy.updatedEmails.isEmpty)
    }

    @Test("Editing the email clears its error")
    func editingClearsError() async {
        let sut = makeStore(state: .init(email: "foo@", emailError: .emailIsInvalid))

        sut.send(.emailChanged("foo@example.com"))
        await sut.finish()

        #expect(sut.state.email == "foo@example.com")
        #expect(sut.state.emailError == nil)
    }

    // MARK: Consent

    @Test("The first submit asks for consent before sending")
    func firstSubmitAsksForConsent() async {
        let sut = makeStore(state: .init(email: "user@example.com"))

        sut.send(.submitTapped)
        await sut.finish()

        #expect(sut.state.isAskingConsent)
        #expect(!sut.state.isSubmitting)
        #expect(spy.updatedEmails.isEmpty)
    }

    @Test("Agreeing closes the consent screen and sends the email once it is gone")
    func consentSends() async throws {
        let sut = makeStore(state: .init(email: "user@example.com", isAskingConsent: true))

        sut.send(.consentAccepted)
        #expect(sut.state.hasConsented)
        #expect(!sut.state.isAskingConsent)
        #expect(!sut.state.isSubmitting)

        sut.send(.consentDismissed)
        #expect(sut.state.isSubmitting)
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(spy.updatedEmails == ["user@example.com"])
    }

    @Test("A second agree while the consent screen closes is ignored")
    func consentAcceptedTwice() async {
        let sut = makeStore(state: .init(email: "user@example.com", isAskingConsent: true))

        sut.send(.consentAccepted)
        sut.send(.consentAccepted)
        await sut.finish()

        #expect(sut.state.hasConsented)
        #expect(!sut.state.isAskingConsent)
    }

    @Test("Closing the consent screen sends nothing and asks again on the next submit")
    func decliningConsent() async {
        let sut = makeStore(state: .init(email: "user@example.com", isAskingConsent: true))

        sut.send(.consentRejected)
        sut.send(.consentDismissed)
        await sut.finish()

        #expect(!sut.state.isAskingConsent)
        #expect(!sut.state.hasConsented)
        #expect(!sut.state.isSubmitting)
        #expect(spy.updatedEmails.isEmpty)

        sut.send(.submitTapped)
        await sut.finish()

        #expect(sut.state.isAskingConsent)
    }

    @Test("Once agreed, later submits don't ask again")
    func consentRemembered() async throws {
        let sut = makeStore(state: .init(email: "user@example.com", hasConsented: true))

        sut.send(.submitTapped)
        #expect(!sut.state.isAskingConsent)
        #expect(sut.state.isSubmitting)
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(spy.updatedEmails == ["user@example.com"])
    }

    // MARK: Update

    @Test("A successful update shows the credentials for the trimmed email")
    func updateSucceeds() async throws {
        let sut = makeStore(state: .init(email: " user@example.com\n", hasConsented: true))

        sut.send(.submitTapped)
        let action = try #require(await sut.receive())
        await sut.finish()

        #expect(action == .updateSucceeded(email: "user@example.com", credentials: .stub))
        #expect(spy.updatedEmails == ["user@example.com"])
        #expect(!sut.state.isSubmitting)
        #expect(sut.state.step == .done(email: "user@example.com", credentials: .stub))
    }

    @Test("A failed update clears the email and explains")
    func updateFails() async throws {
        spy.updateSucceeds = false
        let sut = makeStore(state: .init(email: "user@example.com", hasConsented: true))

        sut.send(.submitTapped)
        #expect(try #require(await sut.receive()) == .updateFailed)
        await sut.finish()

        #expect(!sut.state.isSubmitting)
        #expect(sut.state.email == "")
        #expect(sut.state.alert == .updateFailed)
        #expect(sut.state.step == .form)
    }

    @Test("From the Dashboard, dismissing the failure leaves the form up to try again")
    func dashboardFailureStaysOnForm() async {
        let sut = makeStore(state: .init(alert: .updateFailed))

        sut.send(.alertDismissed)
        await sut.finish()

        #expect(sut.state.alert == nil)
        #expect(sut.state.step == .form)
        #expect(spy.emittedOutputs.isEmpty)
    }

    // MARK: After a purchase

    @Test("After a purchase, a successful update shows the sign-up credentials")
    func purchaseUpdateSucceeds() async throws {
        let sut = makeStore(state: .init(origin: .purchase, email: "user@example.com", hasConsented: true))

        sut.send(.submitTapped)
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(sut.state.step == .done(email: "user@example.com", credentials: .stub))
    }

    @Test("After a purchase, with no credentials to show, the flow finishes")
    func purchaseWithoutCredentialsFinishes() async throws {
        spy.credentials = nil
        let sut = makeStore(state: .init(origin: .purchase, email: "user@example.com", hasConsented: true))

        sut.send(.submitTapped)
        #expect(try #require(await sut.receive()) == .updateSucceeded(email: "user@example.com", credentials: nil))
        await sut.finish()

        #expect(sut.state.step == .form)
        // Stays busy so the form can't be sent again while the host moves on.
        #expect(sut.state.isSubmitting)
        #expect(spy.emittedOutputs == [.finished])
    }

    @Test("After a purchase, dismissing the failure carries on to the credentials")
    func purchaseFailureContinues() async throws {
        let sut = makeStore(state: .init(origin: .purchase, alert: .updateFailed))

        sut.send(.alertDismissed)
        #expect(try #require(await sut.receive()) == .continuedAfterFailure(credentials: .stub))
        await sut.finish()

        #expect(sut.state.alert == nil)
        #expect(sut.state.step == .done(email: nil, credentials: .stub))
    }

    @Test("After a purchase, a failure with no credentials to show finishes")
    func purchaseFailureWithoutCredentialsFinishes() async throws {
        spy.credentials = nil
        let sut = makeStore(state: .init(origin: .purchase, alert: .updateFailed))

        sut.send(.alertDismissed)
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(sut.state.step == .form)
        #expect(spy.emittedOutputs == [.finished])
    }

    @Test("After a purchase, logging out isn't offered")
    func purchaseCannotLogOut() async {
        let sut = makeStore(state: .init(origin: .purchase))

        sut.send(.logoutTapped)
        await sut.finish()

        #expect(!sut.state.canLogOut)
        #expect(!sut.state.isLoggingOut)
        #expect(spy.logoutCallCount == 0)
    }

    @Test("Submits while one is in flight are ignored")
    func submitsWhileSubmittingAreIgnored() async throws {
        let sut = makeStore(state: .init(email: "user@example.com", hasConsented: true))

        sut.send(.submitTapped)
        sut.send(.submitTapped)
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(spy.updatedEmails.count == 1)
    }

    // MARK: Sign in with Apple

    @Test("The email Apple shares is remembered and submitted")
    func appleIDSharesEmail() async throws {
        let sut = makeStore()

        sut.send(.appleIDAuthorized(email: "abc@privaterelay.appleid.com"))
        #expect(try #require(await sut.receive()) == .appleIDEmailResolved("abc@privaterelay.appleid.com"))
        await sut.finish()

        #expect(spy.storedAppleIDEmails == ["abc@privaterelay.appleid.com"])
        #expect(sut.state.email == "abc@privaterelay.appleid.com")
        // Still asks for consent first, as a typed email would.
        #expect(sut.state.isAskingConsent)
    }

    @Test("Without an email from Apple, the one it shared before is used")
    func appleIDFallsBackToStoredEmail() async throws {
        spy.storedAppleIDEmail = "abc@privaterelay.appleid.com"
        let sut = makeStore(state: .init(hasConsented: true))

        sut.send(.appleIDAuthorized(email: nil))
        #expect(try #require(await sut.receive()) == .appleIDEmailResolved("abc@privaterelay.appleid.com"))
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(spy.storedAppleIDEmails.isEmpty)
        #expect(spy.updatedEmails == ["abc@privaterelay.appleid.com"])
    }

    @Test("With no email from Apple at all, the field asks for one")
    func appleIDWithoutAnyEmail() async throws {
        let sut = makeStore(state: .init(email: "typed@example.com", hasConsented: true))

        sut.send(.appleIDAuthorized(email: ""))
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(sut.state.email == "")
        #expect(sut.state.emailError == .emailIsEmpty)
        #expect(spy.updatedEmails.isEmpty)
    }

    // MARK: Leaving

    @Test("Closing forgets the password and finishes")
    func closing() async {
        let sut = makeStore(state: .init(step: .done(email: "user@example.com", credentials: .stub)))

        sut.send(.closeTapped)
        await sut.finish()

        #expect(spy.clearPasswordCallCount == 1)
        #expect(spy.emittedOutputs == [.finished])
    }

    @Test("Logging out tells the host")
    func loggingOut() async throws {
        let sut = makeStore()

        sut.send(.logoutTapped)
        #expect(sut.state.isLoggingOut)
        #expect(try #require(await sut.receive()) == .logoutFinished(succeeded: true))
        await sut.finish()

        #expect(spy.logoutCallCount == 1)
        #expect(spy.emittedOutputs == [.loggedOut])
    }

    @Test("A failed logout keeps the screen up")
    func logoutFails() async throws {
        spy.logoutSucceeds = false
        let sut = makeStore()

        sut.send(.logoutTapped)
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(!sut.state.isLoggingOut)
        #expect(spy.emittedOutputs.isEmpty)
    }

    @Test("Submitting is ignored while logging out")
    func submitWhileLoggingOut() async {
        let sut = makeStore(state: .init(email: "user@example.com", hasConsented: true, isLoggingOut: true))

        sut.send(.submitTapped)
        await sut.finish()

        #expect(!sut.state.isSubmitting)
        #expect(spy.updatedEmails.isEmpty)
    }
}
