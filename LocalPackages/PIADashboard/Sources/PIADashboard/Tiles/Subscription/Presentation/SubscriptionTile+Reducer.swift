//
//  SubscriptionTile+Reducer.swift
//  PIADashboard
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

#if os(iOS)
    import CoreArchitecture

    extension SubscriptionTile {

        enum EffectID: Hashable {
            case subscriptionUpdates
        }

        struct Reducer: Sendable {
            let dependencies: Dependencies

            func reduce(_ state: inout State, _ action: Action) -> Effect<Action>? {
                switch action {
                case .onAppear:
                    // Re-appearing restarts the stream under the same id rather than adding a second one,
                    // and recounts the days left.
                    return observeSubscription

                case .summaryChanged(let summary):
                    state.summary = summary
                    return nil
                }
            }

            private var observeSubscription: Effect<Action> {
                .stream(id: EffectID.subscriptionUpdates) { [dependencies] send in
                    send(.summaryChanged(currentSummary(dependencies)))
                    for await _ in dependencies.subscriptionUpdates() {
                        send(.summaryChanged(currentSummary(dependencies)))
                    }
                }
            }
        }

        @MainActor
        static func currentSummary(_ dependencies: Dependencies) -> Summary? {
            dependencies.currentSubscription().map { Summary($0, now: dependencies.now()) }
        }
    }
#endif
