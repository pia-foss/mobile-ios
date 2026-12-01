//
//  AddEmailAfterPurchaseCoordinatorTests.swift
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
final class AddEmailAfterPurchaseCoordinatorTests: XCTestCase {

    private var navigation: UINavigationController!
    private var window: UIWindow!
    private var cancellables: Set<AnyCancellable> = []
    private var finishedFrom: [UIViewController] = []
    private var completed = false

    override func setUp() {
        super.setUp()
        navigation = UINavigationController(rootViewController: UIViewController())
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = navigation
        window.isHidden = false
        cancellables = []
        finishedFrom = []
        completed = false
    }

    private func makeSUT(navigation: UINavigationController) -> AddEmailAfterPurchaseCoordinator {
        let sut = AddEmailAfterPurchaseCoordinator(
            user: UserAccount.makeStub(email: ""),
            accountProvider: AccountProviderMock(),
            navigation: navigation
        )
        sut.output
            .sink(
                receiveCompletion: { [weak self] _ in self?.completed = true },
                receiveValue: { [weak self] output in
                    switch output {
                    case .finished(let topViewController):
                        self?.finishedFrom.append(topViewController)
                    }
                }
            )
            .store(in: &cancellables)
        return sut
    }

    override func tearDown() {
        window.isHidden = true
        window = nil
        super.tearDown()
    }

    /// The coordinator replaces the stack with an animation, so the change lands a moment later.
    private func waitForTransition(from previous: UIViewController?) {
        let deadline = Date().addingTimeInterval(2)
        while navigation.viewControllers.first === previous, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
    }

    /// The in-progress screen is replaced, so there is no way back to it.
    func testStartShowsTheEmailStepAsTheOnlyScreen() {
        let previous = navigation.viewControllers.first
        let sut = makeSUT(navigation: navigation)

        sut.start()
        waitForTransition(from: previous)

        XCTAssertEqual(navigation.viewControllers.count, 1)
        XCTAssertFalse(navigation.viewControllers.first === previous)
        XCTAssertTrue(navigation.isNavigationBarHidden)
        XCTAssertFalse(completed)
    }

    func testFinishingReportsTheEmailStepAndEnds() {
        let previous = navigation.viewControllers.first
        let sut = makeSUT(navigation: navigation)
        sut.start()
        waitForTransition(from: previous)
        let emailStep = navigation.viewControllers.first

        sut.handle(.finished)

        XCTAssertEqual(finishedFrom.count, 1)
        XCTAssertTrue(finishedFrom.first === emailStep)
        XCTAssertTrue(completed)
    }

    /// Review finding: `.loggedOut` used to leave the stream open, so whoever awaited the flow
    /// (`startAsync()`) would wait forever.
    func testLoggingOutEndsWithoutAResult() {
        let sut = makeSUT(navigation: navigation)
        sut.start()

        sut.handle(.loggedOut)

        XCTAssertTrue(finishedFrom.isEmpty)
        XCTAssertTrue(completed)
    }

    func testStartingWithoutANavigationEndsWithoutAResult() {
        var sut: AddEmailAfterPurchaseCoordinator!
        autoreleasepool {
            sut = makeSUT(navigation: UINavigationController())
        }

        sut.start()

        XCTAssertTrue(finishedFrom.isEmpty)
        XCTAssertTrue(completed)
    }

    /// `startAsync()` returns once `.loggedOut` ends the flow, rather than awaiting forever.
    func testAwaitingTheFlowReturnsWhenItEndsWithoutAResult() async {
        let sut = makeSUT(navigation: navigation)

        Task { @MainActor in sut.handle(.loggedOut) }
        let output = await sut.startAsync()

        XCTAssertNil(output)
    }
}
