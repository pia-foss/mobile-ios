//
//  SignupProgressCoordinatorTests.swift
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

import Combine
import PIALibrary
import UIKit
import XCTest

@testable import PIA_VPN

@MainActor
final class SignupProgressCoordinatorTests: XCTestCase {

    private var presenter: UINavigationController!
    private var window: UIWindow!
    private var cancellables: Set<AnyCancellable> = []
    private var authenticated: [UserAccount] = []
    private var completed = false

    override func setUp() {
        super.setUp()
        presenter = UINavigationController(rootViewController: UIViewController())
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = presenter
        window.isHidden = false
        cancellables = []
        authenticated = []
        completed = false
    }

    override func tearDown() {
        window.isHidden = true
        window = nil
        super.tearDown()
    }

    private func makeSUT(presenter: UIViewController) -> SignupProgressCoordinator {
        let sut = SignupProgressCoordinator(
            request: SignupRequest(email: ""),
            accountProvider: AccountProviderMock(),
            presenter: presenter
        )
        sut.output
            .sink(
                receiveCompletion: { [weak self] _ in self?.completed = true },
                receiveValue: { [weak self] output in
                    switch output {
                    case .didAuthenticate(let user, _):
                        self?.authenticated.append(user)
                    }
                }
            )
            .store(in: &cancellables)
        return sut
    }

    /// Presentation and stack changes are animated, so they land a moment later.
    private func waitUntil(_ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(2)
        while !condition(), Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
    }

    private var presentedNavigation: UINavigationController? {
        presenter.presentedViewController as? UINavigationController
    }

    /// Starts the flow and returns the screen it put on top.
    private func start(_ sut: SignupProgressCoordinator) throws -> UIViewController {
        sut.start()
        waitUntil { presentedNavigation != nil }
        return try XCTUnwrap(presentedNavigation?.topViewController)
    }

    func testStartPresentsTheProgressScreenFullScreen() throws {
        let sut = makeSUT(presenter: presenter)

        _ = try start(sut)

        XCTAssertEqual(presentedNavigation?.modalPresentationStyle, .fullScreen)
        XCTAssertEqual(presentedNavigation?.viewControllers.count, 1)
        XCTAssertFalse(completed)
    }

    /// A purchase the backend already knew (restored) skips the email step.
    func testAnAccountWithAnEmailAuthenticatesDirectly() throws {
        let sut = makeSUT(presenter: presenter)
        _ = try start(sut)

        sut.handle(.didSignup(UserAccount.makeStub(email: "user@example.com")))

        XCTAssertEqual(authenticated.map(\.credentials.username), ["username"])
        XCTAssertTrue(completed)
    }

    /// Every flow, the restored purchase included, hands an account without an email to the email
    /// step instead of leaving the spinner up.
    func testAnAccountWithoutAnEmailGoesToTheEmailStep() throws {
        let sut = makeSUT(presenter: presenter)
        let progress = try start(sut)

        sut.handle(.didSignup(UserAccount.makeStub(email: "")))
        waitUntil { presentedNavigation?.viewControllers.first !== progress }

        XCTAssertEqual(presentedNavigation?.viewControllers.count, 1)
        XCTAssertFalse(presentedNavigation?.viewControllers.first === progress)
        XCTAssertTrue(authenticated.isEmpty)
        XCTAssertFalse(completed)
    }

    func testClosingDismissesAndEndsWithoutAResult() throws {
        let sut = makeSUT(presenter: presenter)
        _ = try start(sut)

        sut.handle(.close)
        waitUntil { presenter.presentedViewController == nil }

        XCTAssertNil(presenter.presentedViewController)
        XCTAssertTrue(authenticated.isEmpty)
        XCTAssertTrue(completed)
    }

    func testStartingWithoutAPresenterEndsWithoutAResult() {
        var sut: SignupProgressCoordinator!
        autoreleasepool {
            sut = makeSUT(presenter: UIViewController())
        }

        sut.start()

        XCTAssertTrue(authenticated.isEmpty)
        XCTAssertTrue(completed)
    }
}
