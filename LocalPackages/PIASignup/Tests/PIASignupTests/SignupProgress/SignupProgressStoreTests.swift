//
//  SignupProgressStoreTests.swift
//  PIASignupTests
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

@testable import PIASignup

@MainActor
struct SignupProgressStoreTests {

    private let spy = SignupProgressDependencySpy()

    private func makeStore(
        state: SignupProgress.State = SignupProgress.State()
    ) -> TestStore<SignupProgress.State, SignupProgress.Action> {
        TestStore(
            initial: state,
            reduce: SignupProgress.Reducer(dependencies: spy.makeDependencies()).reduce
        )
    }

    @Test("Appearing signs up and hands the account to the host")
    func signupSucceeds() async throws {
        let sut = makeStore()

        sut.send(.onAppear)
        #expect(sut.state.phase == .creating)
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(spy.signupCallCount == 1)
        #expect(spy.emittedOutputs == [.didSignup(.stub)])
    }

    @Test("Appearing again while signing up doesn't sign up twice")
    func secondAppearIgnored() async throws {
        let sut = makeStore()

        sut.send(.onAppear)
        sut.send(.onAppear)
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(spy.signupCallCount == 1)
    }

    @Test("No connection shows the unreachable phase, and retrying signs up again")
    func unreachableThenRetry() async throws {
        spy.signupResults = [.failure(.unreachable), .success(.stub)]
        let sut = makeStore()

        sut.send(.onAppear)
        _ = try #require(await sut.receive())
        #expect(sut.state.phase == .unreachable)
        #expect(spy.emittedOutputs.isEmpty)

        sut.send(.retryTapped)
        #expect(sut.state.phase == .creating)
        _ = try #require(await sut.receive())
        await sut.finish()

        #expect(spy.signupCallCount == 2)
        #expect(spy.emittedOutputs == [.didSignup(.stub)])
    }

    @Test("A refused signup shows the failure phase, and closing ends the flow")
    func failureThenClose() async throws {
        spy.signupResults = [.failure(.failed)]
        let sut = makeStore()

        sut.send(.onAppear)
        _ = try #require(await sut.receive())
        #expect(sut.state.phase == .failed)

        sut.send(.closeTapped)
        await sut.finish()

        #expect(spy.signupCallCount == 1)
        #expect(spy.emittedOutputs == [.close])
    }

    @Test("Retry only applies to the unreachable phase", arguments: [SignupProgress.Phase.idle, .creating, .failed])
    func retryIgnored(phase: SignupProgress.Phase) async {
        let sut = makeStore(state: .init(phase: phase))

        sut.send(.retryTapped)
        await sut.finish()

        #expect(sut.state.phase == phase)
        #expect(spy.signupCallCount == 0)
    }

    @Test("Close only applies to the failure phase", arguments: [SignupProgress.Phase.idle, .creating, .unreachable])
    func closeIgnored(phase: SignupProgress.Phase) async {
        let sut = makeStore(state: .init(phase: phase))

        sut.send(.closeTapped)
        await sut.finish()

        #expect(sut.state.phase == phase)
        #expect(spy.emittedOutputs.isEmpty)
    }

    @Test("A response outside the creating phase is ignored")
    func staleResponseIgnored() async {
        let sut = makeStore(state: .init(phase: .unreachable))

        sut.send(.signupResponse(.success(.stub)))
        await sut.finish()

        #expect(sut.state.phase == .unreachable)
        #expect(spy.emittedOutputs.isEmpty)
    }

    @Test(
        "The live dependency maps library errors",
        arguments: [
            (ClientError.internetUnreachable, SignupProgressError.unreachable),
            (.badReceipt, .failed),
            (.unexpectedReply, .failed)
        ]
    )
    func liveMapsErrors(error: ClientError, expected: SignupProgressError) async {
        let dependencies = SignupProgress.Dependencies.live(signup: { .failure(error) }, emit: { _ in })

        #expect(await dependencies.signup() == .failure(expected))
    }

    @Test("The live dependency passes the account through")
    func liveSucceeds() async {
        let dependencies = SignupProgress.Dependencies.live(signup: { .success(.stub) }, emit: { _ in })

        #expect(await dependencies.signup() == .success(.stub))
    }
}
