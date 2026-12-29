//
//  ProtectedDataGateTests.swift
//  PIA VPNTests
//
//  Created by Mario on 22/10/26.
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

import UIKit
import XCTest

@testable import PIA_VPN

@MainActor
final class ProtectedDataGateTests: XCTestCase {

    private var notificationCenter: NotificationCenter!

    override func setUp() {
        super.setUp()
        notificationCenter = NotificationCenter()
    }

    private func postUnlock() {
        notificationCenter.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
    }

    func test_returnsImmediately_whenProtectedDataIsAvailable() async {
        let sut = ProtectedDataGate(isProtectedDataAvailable: { true }, notificationCenter: notificationCenter)

        await sut.waitUntilAvailable()
    }

    func test_waitsForUnlock_whenProtectedDataIsUnavailable() async {
        let checked = AsyncStream<Void>.makeStream()
        let sut = ProtectedDataGate(
            isProtectedDataAvailable: {
                checked.continuation.yield()
                return false
            },
            notificationCenter: notificationCenter
        )
        var didReturn = false

        let waiting = Task {
            await sut.waitUntilAvailable()
            didReturn = true
        }

        var iterator = checked.stream.makeAsyncIterator()
        await iterator.next()
        await Task.yield()
        XCTAssertFalse(didReturn)

        postUnlock()
        await waiting.value
        XCTAssertTrue(didReturn)
    }

    func test_doesNotMissAnUnlock_betweenTheCheckAndTheWait() async {
        let sut = ProtectedDataGate(
            isProtectedDataAvailable: { [unowned self] in
                // The device unlocks right after reading as locked.
                postUnlock()
                return false
            },
            notificationCenter: notificationCenter
        )

        await sut.waitUntilAvailable()
    }
}
