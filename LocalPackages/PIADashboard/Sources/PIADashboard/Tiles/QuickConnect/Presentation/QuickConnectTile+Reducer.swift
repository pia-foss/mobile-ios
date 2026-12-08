//
//  QuickConnectTile+Reducer.swift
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

    extension QuickConnectTile {

        enum EffectID: Hashable {
            case entriesUpdates
        }

        struct Reducer: Sendable {
            let dependencies: Dependencies

            func reduce(_ state: inout State, _ action: Action) -> Effect<Action>? {
                switch action {
                case .onAppear:
                    // Re-appearing restarts the stream under the same id rather than adding a second one.
                    return observeEntries

                case .entriesChanged(let entries):
                    state.entries = entries
                    return nil

                case .serverTapped(let entry):
                    guard !entry.isOffline else { return nil }
                    let server = entry.server
                    return .fireAndForget { [dependencies] in
                        dependencies.emit(.selectServer(server))
                    }
                }
            }

            private var observeEntries: Effect<Action> {
                .stream(id: EffectID.entriesUpdates) { [dependencies] send in
                    send(.entriesChanged(dependencies.currentEntries()))
                    for await _ in dependencies.entriesUpdates() {
                        send(.entriesChanged(dependencies.currentEntries()))
                    }
                }
            }
        }
    }
#endif
