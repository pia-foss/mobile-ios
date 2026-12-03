//
//  SignupProgress+Reducer.swift
//  PIASignup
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

extension SignupProgress {
    struct Reducer: Sendable {
        let dependencies: Dependencies

        func reduce(_ state: inout State, _ action: Action) -> Effect<Action>? {
            switch action {
            case .onAppear:
                // The screen can appear again (e.g. after a modal on top); sign up only once.
                guard state.phase == .idle else { return nil }
                return signup(&state)

            case .retryTapped:
                guard state.phase == .unreachable else { return nil }
                return signup(&state)

            case .signupResponse(.success(let user)):
                guard state.phase == .creating else { return nil }
                // Stays on the spinner: the host takes over the navigation from here.
                return emit(.didSignup(user))

            case .signupResponse(.failure(let error)):
                guard state.phase == .creating else { return nil }
                switch error {
                case .unreachable: state.phase = .unreachable
                case .failed: state.phase = .failed
                }
                return nil

            case .closeTapped:
                guard state.phase == .failed else { return nil }
                return emit(.close)
            }
        }

        private func signup(_ state: inout State) -> Effect<Action> {
            state.phase = .creating
            return .task { [dependencies] in
                .signupResponse(await dependencies.signup())
            }
        }

        private func emit(_ output: Output) -> Effect<Action> {
            .fireAndForget { [dependencies] in dependencies.emit(output) }
        }
    }
}
