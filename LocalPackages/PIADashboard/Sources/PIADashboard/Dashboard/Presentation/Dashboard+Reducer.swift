//
//  Dashboard+Reducer.swift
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
    import Foundation
    import PIALibrary

    extension Dashboard {

        enum EffectID: Hashable {
            case fixedTileUpdates
            case connectionUpdates
            case connectionTimer
            case settingsChanges
            case tunnelStateChanges
            case accountEvents
            case serverSelections
        }

        struct Reducer: Sendable {
            let dependencies: Dependencies

            func reduce(_ state: inout State, _ action: Action) -> Effect<Action>? {
                switch action {
                case .onAppear:
                    // The fixed tile and the connection may have changed while another screen was on top.
                    // Re-appearing restarts the streams under the same ids rather than adding second ones.
                    return .merge(observeFixedTile, observeConnection)

                case .menuTapped:
                    // The button is hidden while editing.
                    guard state.status == .normal else { return nil }
                    return .fireAndForget { [dependencies] in dependencies.emit(.toggleMenu) }

                case .editTapped:
                    state.status = .edit
                    return nil

                case .doneTapped:
                    state.status = .normal
                    return nil

                case .visibilityToggled(let tile):
                    guard !AvailableTiles.fixedTiles().contains(tile) else { return nil }
                    if state.visibleTiles.contains(tile) {
                        state.visibleTiles.removeAll { $0 == tile }
                    } else {
                        state.visibleTiles.append(tile)
                    }
                    let ordered = state.orderedTiles
                    state.visibleTiles = ordered.filter(state.visibleTiles.contains)
                    let visible = state.visibleTiles
                    return .fireAndForget { [dependencies] in dependencies.saveVisibleTiles(visible) }

                case .tilesMoved(let source, let destination):
                    // Reordering only happens while editing, when the list shows every tile.
                    guard state.status == .edit else { return nil }
                    state.orderedTiles.move(fromOffsets: source, toOffset: destination)
                    let ordered = state.orderedTiles
                    state.visibleTiles = ordered.filter(state.visibleTiles.contains)
                    return .fireAndForget { [dependencies] in dependencies.saveOrderedTiles(ordered) }

                case .fixedTileChanged(let fixedTile):
                    state.fixedTile = fixedTile
                    return nil

                case .feedback(let feedback):
                    // The rating manager then reports a fixed tile update, which hides the tile.
                    return .fireAndForget { [dependencies] in
                        switch feedback {
                        case .positive: dependencies.ratePositive()
                        case .negative: dependencies.rateNegative()
                        case .dismiss: dependencies.dismissFeedback()
                        }
                    }

                case .promoOffer(.showDetails):
                    return .fireAndForget { [dependencies] in dependencies.emit(.showPromoOfferDetails) }

                case .promoOffer(.dismiss):
                    // As with feedback, a fixed tile update follows and hides the tile.
                    return .fireAndForget { [dependencies] in dependencies.dismissPromoOffer() }

                case .message(let message):
                    return .fireAndForget { [dependencies] in
                        switch message {
                        case .open: dependencies.openMessage()
                        case .dismiss: dependencies.dismissMessage()
                        }
                    }

                case .favoriteServers(.selectServer(let server)),
                    .quickConnect(.selectServer(let server)):
                    return serverSelected(server)

                case .quickSettings(let output):
                    return .fireAndForget { [dependencies] in dependencies.emit(.quickSettings(output)) }

                case .regionTapped:
                    guard state.status == .normal else { return nil }
                    return .fireAndForget { [dependencies] in dependencies.emit(.showRegionList) }

                case .connectionChanged, .timerTicked, .connectButtonTapped, .connectFinished, .disconnectFinished,
                    .serverSelected, .alertPresented, .alertConfirmed, .alertDismissed, .settingsChanged,
                    .account:
                    return reduceConnection(&state, action)
                }
            }

            private var observeFixedTile: Effect<Action> {
                .stream(id: EffectID.fixedTileUpdates) { [dependencies] send in
                    send(.fixedTileChanged(dependencies.currentFixedTile()))
                    for await _ in dependencies.fixedTileUpdates() {
                        send(.fixedTileChanged(dependencies.currentFixedTile()))
                    }
                }
            }
        }
    }
#endif
