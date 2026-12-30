//
//  FirstResultTests.swift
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

@Suite("firstResult(within:orElse:)")
struct FirstResultTests {
    @Test("A fast operation's value is returned")
    func returnsTheOperationsValue() async {
        let result = await firstResult(within: 5, orElse: "fallback") {
            "value"
        }

        #expect(result == "value")
    }

    @Test("A slow operation times out to the fallback without being waited for")
    func timesOutToTheFallback() async {
        let clock = ContinuousClock()
        let start = clock.now

        let result = await firstResult(within: 0.1, orElse: "fallback") {
            try? await Task.sleep(nanoseconds: 10 * 1_000_000_000)
            return "value"
        }

        #expect(result == "fallback")
        #expect(clock.now - start < .seconds(5))
    }

    @Test("The slow operation is cancelled once the fallback wins")
    func cancelsTheSlowOperation() async {
        let cancelled = AsyncStream<Bool>.makeStream()

        _ = await firstResult(within: 0.1, orElse: "fallback") {
            let didSleep = (try? await Task.sleep(nanoseconds: 10 * 1_000_000_000)) != nil
            cancelled.continuation.yield(!didSleep)
            cancelled.continuation.finish()
            return "value"
        }

        var iterator = cancelled.stream.makeAsyncIterator()
        #expect(await iterator.next() == true)
    }
}
