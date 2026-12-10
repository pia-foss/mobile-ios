//
//  DashboardView.swift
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
    import PIAAssetsMobile
    import PIADesignSystem
    import PIALibrary
    import PIALocalizations
    import PIASwiftUI
    import SwiftUI

    /// The iOS dashboard's tiles. The host puts it in a navigation stack, which shows the Edit and Done buttons.
    public struct DashboardView: View {
        @StateObject private var store: DashboardStore
        private let dependencies: Dashboard.Dependencies

        public init(dependencies: Dashboard.Dependencies) {
            self.init(
                initialState: Dashboard.State(
                    orderedTiles: dependencies.orderedTiles(),
                    visibleTiles: dependencies.visibleTiles(),
                    fixedTile: dependencies.currentFixedTile()
                ),
                dependencies: dependencies
            )
        }

        init(initialState: Dashboard.State, dependencies: Dashboard.Dependencies) {
            _store = StateObject(wrappedValue: DashboardStore(initialState: initialState, dependencies: dependencies))
            self.dependencies = dependencies
        }

        public var body: some View {
            List {
                if let fixedTile = store.state.shownFixedTile {
                    Section {
                        row { fixedTileView(fixedTile) }
                    }
                }
                Section {
                    ForEach(store.state.listedTiles, id: \.self) { tile in
                        row {
                            TileContainer(
                                tile: tile,
                                status: store.state.status,
                                isVisible: store.state.visibleTiles.contains(tile),
                                showsDisclosure: tile == .region,
                                onToggleVisibility: { store.send(.visibilityToggled(tile)) }
                            ) {
                                DashboardTileContent(
                                    tile: tile,
                                    favoriteServers: {
                                        dependencies.favoriteServers { output in
                                            store.send(.favoriteServers(output))
                                        }
                                    },
                                    quickConnect: {
                                        dependencies.quickConnect { output in
                                            store.send(.quickConnect(output))
                                        }
                                    },
                                    send: store.send
                                )
                            }
                        }
                        .moveDisabled(store.state.status == .normal)
                    }
                    .onMove { store.send(.tilesMoved(from: $0, to: $1)) }
                }
            }
            .listStyle(.plain)
            // The list only reorders in its own edit mode, which also draws the reorder controls.
            .environment(\.editMode, .constant(store.state.status == .edit ? .active : .inactive))
            .hidingListBackground()
            .background(Color.pia.background.ignoresSafeArea())
            .animation(.default, value: store.state.status)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    editButton
                }
            }
            .onAppear { store.send(.onAppear) }
        }

        /// A tile with no list insets or separator, and the 1 pt gap that separates tiles.
        private func row<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
            content()
                .padding(.bottom, 1)
                .background(Color.pia.outline)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                // Behind the reorder control too, so it sits on the tile's background.
                .listRowBackground(Color.pia.background)
        }

        @ViewBuilder
        private func fixedTileView(_ fixedTile: Dashboard.FixedTile) -> some View {
            switch fixedTile {
            case .promoOffer(let offer):
                TileContainer(tile: .promoOffer) {
                    PromoOfferBannerView(
                        data: offer,
                        onShowDetails: { store.send(.promoOffer(.showDetails)) },
                        onDismiss: { store.send(.promoOffer(.dismiss)) }
                    )
                }
            case .message(let message):
                TileContainer(tile: .messages) {
                    MessageTileView(
                        message: message,
                        onOpen: { store.send(.message(.open)) },
                        onDismiss: { store.send(.message(.dismiss)) }
                    )
                }
            case .feedback:
                TileContainer(tile: .feedback) {
                    FeedbackTileView(
                        onPositiveRating: { store.send(.feedback(.positive)) },
                        onNegativeRating: { store.send(.feedback(.negative)) },
                        onDismiss: { store.send(.feedback(.dismiss)) }
                    )
                }
            }
        }

        @ViewBuilder
        private var editButton: some View {
            switch store.state.status {
            case .normal:
                Button {
                    store.send(.editTapped)
                } label: {
                    Image(asset: Asset.Piax.Global.iconEditTile)
                }
                .accessibilityLabel(L10n.Menu.Accessibility.Edit.tile)
            case .edit:
                Button(L10n.Global.done) {
                    store.send(.doneTapped)
                }
            }
        }
    }

    #if DEBUG
        extension Dashboard.Dependencies {
            static func preview(fixedTile: Dashboard.FixedTile?) -> Self {
                Self(
                    orderedTiles: { AvailableTiles.defaultOrderedTiles() },
                    visibleTiles: { AvailableTiles.defaultTiles() },
                    saveOrderedTiles: { _ in },
                    saveVisibleTiles: { _ in },
                    currentFixedTile: { fixedTile },
                    fixedTileUpdates: { AsyncStream { _ in } },
                    ratePositive: {},
                    rateNegative: {},
                    dismissFeedback: {},
                    dismissPromoOffer: {},
                    openMessage: {},
                    dismissMessage: {},
                    favoriteServers: { _ in .preview([]) },
                    quickConnect: { _ in .preview([]) },
                    emit: { _ in }
                )
            }
        }

        private struct DashboardPreview: View {
            let status: TileStatus
            var fixedTile: Dashboard.FixedTile? = .feedback

            var body: some View {
                NavigationView {
                    DashboardView(
                        initialState: Dashboard.State(
                            status: status,
                            orderedTiles: AvailableTiles.defaultOrderedTiles(),
                            visibleTiles: AvailableTiles.defaultTiles(),
                            fixedTile: fixedTile
                        ),
                        dependencies: .preview(fixedTile: fixedTile)
                    )
                    .navigationBarTitleDisplayMode(.inline)
                }
                .navigationViewStyle(.stack)
            }
        }

        #Preview("Normal") { DashboardPreview(status: .normal) }
        #Preview("Edit") { DashboardPreview(status: .edit) }
        #Preview("Normal, dark") { DashboardPreview(status: .normal).environment(\.colorScheme, .dark) }
        #Preview("Edit, dark") { DashboardPreview(status: .edit).environment(\.colorScheme, .dark) }
        #Preview("Promo offer") { DashboardPreview(status: .normal, fixedTile: .promoOffer(.preview)) }
        #Preview("Message") { DashboardPreview(status: .normal, fixedTile: .message(.previewAPI)) }
        #Preview("Message, dark") {
            DashboardPreview(status: .normal, fixedTile: .message(.previewSystem)).environment(\.colorScheme, .dark)
        }
    #endif
#endif
