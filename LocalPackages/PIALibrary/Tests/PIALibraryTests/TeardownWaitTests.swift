//
//  TeardownWaitTests.swift
//  PIALibraryTests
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
import Testing

@testable import PIALibrary

@MainActor
@Suite("Waiting for a tunnel teardown", .timeLimit(.minutes(1)))
struct TeardownWaitTests {

    /// Past the suite's time limit, so a wait that hangs fails the test instead of timing out.
    private let neverTimeout: TimeInterval = 3600

    @Test("Returns at once when the teardown is already over")
    func alreadyDone() async {
        let (changes, _) = AsyncStream<Void>.makeStream()

        await TeardownWait.wait(until: { true }, changes: changes, timeout: neverTimeout)
    }

    @Test("Returns on the status change that ends the teardown")
    func returnsWhenDone() async {
        var isDown = false
        let (changes, continuation) = AsyncStream<Void>.makeStream()

        async let wait: Void = TeardownWait.wait(until: { isDown }, changes: changes, timeout: neverTimeout)
        isDown = true
        continuation.yield()
        await wait
    }

    @Test("Keeps waiting through status changes that don't end the teardown")
    func ignoresOtherChanges() async {
        var isDown = false
        var finished = false
        let (changes, continuation) = AsyncStream<Void>.makeStream()

        let waiting = Task {
            await TeardownWait.wait(until: { isDown }, changes: changes, timeout: neverTimeout)
            finished = true
        }
        continuation.yield()
        continuation.yield()
        for _ in 0..<10 {
            await Task.yield()
        }
        #expect(!finished)

        isDown = true
        continuation.yield()
        await waiting.value
        #expect(finished)
    }

    @Test("Sees a teardown that ended before the first status change was read")
    func changeBufferedBeforeWaiting() async {
        var isDown = false
        let (changes, continuation) = AsyncStream<Void>.makeStream()
        continuation.yield()

        async let wait: Void = TeardownWait.wait(until: { isDown }, changes: changes, timeout: neverTimeout)
        isDown = true
        continuation.yield()
        await wait
    }

    @Test("Gives up after the timeout when the teardown never ends")
    func timesOut() async {
        let (changes, continuation) = AsyncStream<Void>.makeStream()
        defer { continuation.finish() }
        let start = ContinuousClock.now

        await TeardownWait.wait(until: { false }, changes: changes, timeout: 0.05)

        #expect(ContinuousClock.now - start >= .milliseconds(50))
    }
}
