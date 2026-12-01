//
//  SignupInProgressViewControllerTests.swift
//  PIA VPNTests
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

import PIALibrary
import UIKit
import XCTest

@testable import PIA_VPN

/// Where the in-progress screen sends the user once sign-up succeeds.
@MainActor
final class SignupInProgressViewControllerTests: XCTestCase {

    private final class CompletionDelegateSpy: WelcomeCompletionDelegate {
        private(set) var loggedIn: [UserAccount] = []
        private(set) var signedUp: [UserAccount] = []

        func welcomeDidLogin(withUser user: UserAccount, topViewController: UIViewController) {
            loggedIn.append(user)
        }

        func welcomeDidSignup(withUser user: UserAccount, topViewController: UIViewController) {
            signedUp.append(user)
        }
    }

    private var delegate: CompletionDelegateSpy!
    private var emailRequests: [UserAccount] = []

    override func setUp() {
        super.setUp()
        delegate = CompletionDelegateSpy()
        emailRequests = []
    }

    /// Shows the screen, which signs up with `user` as the result.
    private func signUp(returning user: UserAccount) throws {
        let accountProvider = AccountProviderMock()
        accountProvider.signupResult = (user, nil)

        let navigation = StoryboardScene.Signup.initialScene.instantiate()
        let controller = try XCTUnwrap(navigation.topViewController as? SignupInProgressViewController)
        controller.config = .init(
            metadata: SignupMetadata(email: ""),
            accountProvider: accountProvider,
            signupRequest: SignupRequest(email: ""),
            completionDelegate: delegate,
            onNeedsEmail: { [weak self] user in self?.emailRequests.append(user) }
        )

        controller.loadViewIfNeeded()
        controller.beginAppearanceTransition(true, animated: false)
        controller.endAppearanceTransition()
    }

    /// The case behind the review finding: every flow, the restored purchase included, hands an
    /// account without an email to the email step instead of leaving the spinner up.
    func testAnAccountWithoutAnEmailGoesToTheEmailStep() throws {
        try signUp(returning: UserAccount.makeStub(email: ""))

        XCTAssertEqual(emailRequests.map(\.credentials.username), ["username"])
        XCTAssertTrue(delegate.loggedIn.isEmpty)
        XCTAssertTrue(delegate.signedUp.isEmpty)
    }

    /// A purchase the backend already knew (restored) skips the email step and logs in.
    func testAnAccountWithAnEmailLogsInDirectly() throws {
        try signUp(returning: UserAccount.makeStub(email: "user@example.com"))

        XCTAssertEqual(delegate.loggedIn.map(\.credentials.username), ["username"])
        XCTAssertTrue(delegate.signedUp.isEmpty)
        XCTAssertTrue(emailRequests.isEmpty)
    }
}
