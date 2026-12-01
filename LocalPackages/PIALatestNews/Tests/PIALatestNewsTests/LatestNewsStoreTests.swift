//
//  LatestNewsStoreTests.swift
//  PIALatestNewsTests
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
import Testing

@testable import PIALatestNews

@MainActor
struct LatestNewsStoreTests {

    private final class OutputSpy {
        var outputs: [LatestNews.Output] = []
    }

    private let spy = OutputSpy()

    private func makeStore() -> TestStore<LatestNews.State, LatestNews.Action> {
        TestStore(
            initial: LatestNews.State(cards: LatestNews.Card.all),
            reduce: LatestNews.Reducer(dependencies: .init(emit: { [spy] in spy.outputs.append($0) })).reduce
        )
    }

    @Test("Closing asks the host to close")
    func closing() async {
        let sut = makeStore()

        sut.send(.closeTapped)
        await sut.finish()

        #expect(spy.outputs == [.close])
    }

    @Test("The call to action asks the host to run it")
    func callToAction() async {
        let sut = makeStore()

        sut.send(.ctaTapped(.wireGuard))
        await sut.finish()

        #expect(spy.outputs == [.activate(.wireGuard)])
    }

    @Test("Learn more opens the card's link")
    func learnMore() async throws {
        let url = try #require(LatestNews.Card.wireGuard.learnMoreURL)
        let sut = makeStore()

        sut.send(.learnMoreTapped(url))
        await sut.finish()

        #expect(spy.outputs == [.open(url)])
    }
}
