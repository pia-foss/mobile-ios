//
//  DashboardStoreTests.swift
//  PIADashboardTests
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
    import Testing

    @testable import PIADashboard

    @MainActor
    struct DashboardStoreTests {

        private let spy = DashboardDependencySpy()

        private func makeStore(
            state: Dashboard.State = Dashboard.State(
                orderedTiles: [.region, .quickConnect, .ip, .usage],
                visibleTiles: [.region, .ip]
            )
        ) -> TestStore<Dashboard.State, Dashboard.Action> {
            TestStore(initial: state, reduce: Dashboard.Reducer(dependencies: spy.makeDependencies()).reduce)
        }

        // MARK: Appearing

        @Test("Appearing reads the fixed tile, then follows its updates")
        func appearing() async throws {
            let sut = makeStore()
            spy.fixedTile = .feedback

            sut.send(.onAppear)
            // The connection is read on appear too, from its own stream.
            let first = try #require(await sut.receive())
            let second = try #require(await sut.receive())
            #expect([first, second].contains(.fixedTileChanged(.feedback)))
            #expect(sut.state.fixedTile == .feedback)

            spy.fixedTile = nil
            spy.fixedTileUpdates.yield()
            #expect(try #require(await sut.receive()) == .fixedTileChanged(nil))
            spy.fixedTileUpdates.finish()
            await sut.finish()

            #expect(sut.state.fixedTile == nil)
        }

        // MARK: Listed tiles

        @Test("Normal mode lists the visible tiles in the saved order")
        func normalListsVisibleTiles() {
            let state = Dashboard.State(orderedTiles: [.region, .quickConnect, .ip], visibleTiles: [.ip, .region])

            #expect(state.listedTiles == [.region, .ip])
        }

        @Test("Edit mode lists every tile, so hidden ones can be shown again")
        func editListsAllTiles() {
            let state = Dashboard.State(status: .edit, orderedTiles: [.region, .quickConnect, .ip], visibleTiles: [.ip])

            #expect(state.listedTiles == [.region, .quickConnect, .ip])
        }

        @Test("The fixed tile hides while editing")
        func fixedTileHidesWhileEditing() async {
            let sut = makeStore(
                state: Dashboard.State(orderedTiles: [.region], visibleTiles: [.region], fixedTile: .feedback)
            )
            #expect(sut.state.shownFixedTile == .feedback)

            sut.send(.editTapped)
            #expect(sut.state.status == .edit)
            #expect(sut.state.shownFixedTile == nil)

            sut.send(.doneTapped)
            #expect(sut.state.status == .normal)
            #expect(sut.state.shownFixedTile == .feedback)
            await sut.finish()
        }

        // MARK: Show and hide

        @Test("Hiding a tile removes it and saves the visible tiles")
        func hidingTile() async {
            let sut = makeStore()

            sut.send(.visibilityToggled(.region))
            await sut.finish()

            #expect(sut.state.visibleTiles == [.ip])
            #expect(spy.savedVisibleTiles == [[.ip]])
        }

        @Test("Showing a tile puts it back in its saved position")
        func showingTile() async {
            let sut = makeStore()

            sut.send(.visibilityToggled(.quickConnect))
            await sut.finish()

            #expect(sut.state.visibleTiles == [.region, .quickConnect, .ip])
            #expect(spy.savedVisibleTiles == [[.region, .quickConnect, .ip]])
        }

        @Test("Fixed tiles can't be hidden", arguments: AvailableTiles.fixedTiles())
        func fixedTilesCantBeToggled(tile: AvailableTiles) async {
            let sut = makeStore()

            sut.send(.visibilityToggled(tile))
            await sut.finish()

            #expect(sut.state.visibleTiles == [.region, .ip])
            #expect(spy.savedVisibleTiles.isEmpty)
        }

        // MARK: Reordering

        @Test("Moving a tile while editing reorders the tiles and saves the order")
        func movingTile() async {
            var state = Dashboard.State(orderedTiles: [.region, .quickConnect, .ip, .usage], visibleTiles: [.region, .ip])
            state.status = .edit
            let sut = makeStore(state: state)

            sut.send(.tilesMoved(from: IndexSet(integer: 2), to: 0))
            await sut.finish()

            #expect(sut.state.orderedTiles == [.ip, .region, .quickConnect, .usage])
            #expect(sut.state.visibleTiles == [.ip, .region])
            #expect(spy.savedOrderedTiles == [[.ip, .region, .quickConnect, .usage]])
        }

        @Test("Tiles don't move outside edit mode")
        func movingOutsideEditMode() async {
            let sut = makeStore()

            sut.send(.tilesMoved(from: IndexSet(integer: 1), to: 0))
            await sut.finish()

            #expect(sut.state.orderedTiles == [.region, .quickConnect, .ip, .usage])
            #expect(spy.savedOrderedTiles.isEmpty)
        }

        // MARK: Feedback

        @Test(
            "Each feedback button goes to the rating manager",
            arguments: [
                Dashboard.FeedbackAction.positive, .negative, .dismiss
            ])
        func feedback(action: Dashboard.FeedbackAction) async {
            let sut = makeStore()

            sut.send(.feedback(action))
            await sut.finish()

            #expect(spy.feedbackCalls == [action])
        }

        // MARK: Tile outputs

        @Test("A server picked on the Favorite Servers tile connects to it")
        func favoriteServerSelected() async {
            let sut = makeStore()
            let server = makeServer("Germany", country: "DE")

            sut.send(.favoriteServers(.selectServer(server)))
            await sut.finish()

            #expect(spy.connectionCalls == [.connectTo(server)])
            #expect(spy.emittedOutputs.isEmpty)
        }

        @Test("A server picked on the Quick Connect tile connects to it")
        func quickConnectServerSelected() async {
            let sut = makeStore()
            let server = makeServer("Japan", country: "JP")

            sut.send(.quickConnect(.selectServer(server)))
            await sut.finish()

            #expect(spy.connectionCalls == [.connectTo(server)])
            #expect(spy.emittedOutputs.isEmpty)
        }

        @Test("A switched quick setting goes to the host")
        func quickSettings() async {
            let sut = makeStore()

            sut.send(.quickSettings(.killSwitchChanged(isEnabled: true)))
            await sut.finish()

            #expect(spy.emittedOutputs == [.quickSettings(.killSwitchChanged(isEnabled: true))])
        }

        // MARK: Menu

        @Test("The menu button asks the host to toggle the side menu, except while editing")
        func menuTapped() async {
            let sut = makeStore()

            sut.send(.menuTapped)
            sut.send(.editTapped)
            sut.send(.menuTapped)
            await sut.finish()

            #expect(spy.emittedOutputs == [.toggleMenu])
        }

        // MARK: Region

        @Test("Tapping the region tile asks the host for the region list, except while editing")
        func regionTapped() async {
            let sut = makeStore()

            sut.send(.regionTapped)
            sut.send(.editTapped)
            sut.send(.regionTapped)
            await sut.finish()

            #expect(spy.emittedOutputs == [.showRegionList])
        }

        // MARK: Promo offer and messages

        @Test(
            "The fixed tile is the promo offer, else a message, else feedback",
            arguments: [
                (PromoOfferBannerData?.some(.preview), Dashboard.Message?.some(.previewAPI), true, Dashboard.FixedTile?.some(.promoOffer(.preview))),
                (nil, .previewAPI, true, .message(.previewAPI)),
                (nil, nil, true, .feedback),
                (nil, nil, false, nil)
            ]
        )
        func fixedTilePriority(promoOffer: PromoOfferBannerData?, message: Dashboard.Message?, isFeedbackDue: Bool, expected: Dashboard.FixedTile?) {
            #expect(Dashboard.FixedTile(promoOffer: promoOffer, message: message, isFeedbackDue: isFeedbackDue) == expected)
        }

        @Test("The promo offer's details are the host's to show")
        func promoOfferDetails() async {
            let sut = makeStore()

            sut.send(.promoOffer(.showDetails))
            await sut.finish()

            #expect(spy.emittedOutputs == [.showPromoOfferDetails])
        }

        @Test("Dismissing the promo offer is the host's to do")
        func promoOfferDismissed() async {
            let sut = makeStore()

            sut.send(.promoOffer(.dismiss))
            await sut.finish()

            #expect(spy.promoOfferDismissals == 1)
        }

        @Test("Message actions are the host's to run", arguments: [Dashboard.MessageAction.open, .dismiss])
        func messageAction(action: Dashboard.MessageAction) async {
            let sut = makeStore()

            sut.send(.message(action))
            await sut.finish()

            #expect(spy.messageCalls == [action])
        }
    }
#endif
