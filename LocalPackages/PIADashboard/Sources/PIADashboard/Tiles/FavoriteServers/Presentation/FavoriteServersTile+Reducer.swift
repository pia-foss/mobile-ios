//
//  FavoriteServersTile+Reducer.swift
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

    extension FavoriteServersTile {

        enum EffectID: Hashable {
            case favoritesUpdates
        }

        struct Reducer: Sendable {
            let dependencies: Dependencies

            func reduce(_ state: inout State, _ action: Action) -> Effect<Action>? {
                switch action {
                case .onAppear:
                    // Re-appearing restarts the stream under the same id rather than adding a second one.
                    return observeFavorites

                case .favoritesChanged(let favorites):
                    state.favorites = favorites
                    return nil

                case .serverTapped(let favorite):
                    guard !favorite.isOffline else { return nil }
                    let server = favorite.server
                    return .fireAndForget { [dependencies] in
                        dependencies.emit(.selectServer(server))
                    }
                }
            }

            private var observeFavorites: Effect<Action> {
                .stream(id: EffectID.favoritesUpdates) { [dependencies] send in
                    send(.favoritesChanged(dependencies.currentFavorites()))
                    for await _ in dependencies.favoritesUpdates() {
                        send(.favoritesChanged(dependencies.currentFavorites()))
                    }
                }
            }
        }
    }
#endif
