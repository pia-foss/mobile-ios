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
    import PIAAccessibility
    import PIAAssetsMobile
    import PIADesignSystem
    import PIALibrary
    import PIALocalizations
    import PIASwiftUI
    import SwiftUI

    /// The iOS dashboard's tiles. The host puts it in a navigation stack, which shows the Edit and Done buttons.
    public struct DashboardView: View {
        @StateObject private var store: DashboardStore
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.verticalSizeClass) private var verticalSizeClass
        /// Keeps the tiles to a readable width on wide screens.
        @State private var readableInset: CGFloat = 0
        private let dependencies: Dashboard.Dependencies
        private let onHeaderChange: @MainActor (Dashboard.HeaderStyle) -> Void

        /// - Parameter onHeaderChange: Called with the status header whenever it changes, every second while
        ///   connected. The host shows it in its navigation bar.
        public init(
            dependencies: Dashboard.Dependencies,
            onHeaderChange: @escaping @MainActor (Dashboard.HeaderStyle) -> Void = { _ in }
        ) {
            // Not delegating to `init(initialState:)`: Xcode previews can't build a delegating initializer here.
            let initialState = Dashboard.State(
                orderedTiles: dependencies.orderedTiles(),
                visibleTiles: dependencies.visibleTiles(),
                fixedTile: dependencies.currentFixedTile(),
                connection: dependencies.connection.currentConnection()
            )
            _store = StateObject(wrappedValue: DashboardStore(initialState: initialState, dependencies: dependencies))
            self.dependencies = dependencies
            self.onHeaderChange = onHeaderChange
        }

        init(
            initialState: Dashboard.State,
            dependencies: Dashboard.Dependencies,
            onHeaderChange: @escaping @MainActor (Dashboard.HeaderStyle) -> Void = { _ in }
        ) {
            _store = StateObject(wrappedValue: DashboardStore(initialState: initialState, dependencies: dependencies))
            self.dependencies = dependencies
            self.onHeaderChange = onHeaderChange
        }

        private var headerStyle: Dashboard.HeaderStyle {
            Dashboard.HeaderStyle(header: store.state.header, isDark: colorScheme == .dark)
        }

        public var body: some View {
            GeometryReader { proxy in
                let layout = layout(in: proxy)
                HStack(spacing: Dashboard.Layout.headerSpacing) {
                    tileList(headerHeight: layout.stackedHeaderHeight)
                    if case .sideBySide(let headerWidth, _) = layout, store.state.status == .normal {
                        connectionButton
                            .frame(width: headerWidth)
                            .frame(maxHeight: .infinity)
                            .transition(.opacity)
                    }
                }
                // Header and tiles narrow together on wide screens; the
                // reorder controls stay beside the tiles. Folded, the fold decides the pages instead.
                .padding(.horizontal, layout.isFolded ? 0 : readableInset)
            }
            // Measured on the full width, outside the padding.
            .readableContentInset($readableInset)
            .background(Color.pia.background.ignoresSafeArea())
            .animation(.default, value: store.state.status)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarLeading) {
                    // Editing has only Done.
                    if store.state.status == .normal {
                        menuButton
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    editButton
                }
            }
            .onAppear {
                store.send(.onAppear)
                onHeaderChange(headerStyle)
            }
            .onChange(of: headerStyle) { onHeaderChange($0) }
            .alert(
                alertTitle,
                isPresented: store.binding(\.isAlertPresented) { _ in .alertDismissed },
                presenting: store.state.alert,
                actions: alertActions,
                message: alertMessage
            )
        }

        /// The tiles, with the connect button above them unless it sits beside them.
        private func tileList(headerHeight: CGFloat?) -> some View {
            List {
                if let headerHeight, store.state.status == .normal {
                    Section {
                        connectionHeader(height: headerHeight)
                    }
                }
                if let fixedTile = store.state.shownFixedTile {
                    Section {
                        row { fixedTileView(fixedTile) }
                            .dashboardRowIdentifier(fixedTileIdentifier(fixedTile))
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
                        .dashboardRowIdentifier(tile.accessibilityIdentifier)
                        .moveDisabled(store.state.status == .normal)
                    }
                    .onMove { store.send(.tilesMoved(from: $0, to: $1)) }
                }
            }
            .listStyle(.plain)
            // The list only reorders in its own edit mode, which also draws the reorder controls.
            .environment(\.editMode, .constant(store.state.status == .edit ? .active : .inactive))
            .hidingListBackground()
        }

        /// Automation and reconnecting have no title, so their text is the title here.
        private var alertTitle: String {
            switch store.state.alert {
            case .automationBlocksConnection, nil: L10n.Network.Management.Tool.alert
            case .changeLocation: L10n.Dashboard.Vpn.ChangeLocation.Alert.title
            case .reconnectToApply: L10n.Settings.Commit.Messages.shouldReconnect
            }
        }

        @ViewBuilder
        private func alertActions(_ alert: Dashboard.Alert) -> some View {
            switch alert {
            case .automationBlocksConnection:
                Button(L10n.Network.Management.Tool.disable) { store.send(.alertConfirmed(alert)) }
                Button(L10n.Global.close, role: .cancel) {}
            case .changeLocation:
                Button(L10n.Dashboard.Vpn.ChangeLocation.Alert.Button.connect) { store.send(.alertConfirmed(alert)) }
                    .keyboardShortcut(.defaultAction)
                Button(L10n.Global.cancel, role: .cancel) {}
            case .reconnectToApply:
                Button(L10n.Settings.Commit.Buttons.reconnect) { store.send(.alertConfirmed(alert)) }
                    .keyboardShortcut(.defaultAction)
                Button(L10n.Settings.Commit.Buttons.later, role: .cancel) {}
            }
        }

        @ViewBuilder
        private func alertMessage(_ alert: Dashboard.Alert) -> some View {
            if case .changeLocation = alert {
                Text(L10n.Dashboard.Vpn.ChangeLocation.Alert.message)
            }
        }

        /// The connect button, centred in its space. Hidden while editing.
        private var connectionButton: some View {
            ConnectionButton(status: store.state.connectionButtonStatus) {
                store.send(.connectButtonTapped)
            }
            .frame(maxWidth: .infinity)
        }

        /// The connect button as the list's first row.
        private func connectionHeader(height: CGFloat) -> some View {
            connectionButton
                .frame(height: height)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.pia.background)
        }

        private func layout(in proxy: GeometryProxy) -> Dashboard.Layout {
            Dashboard.Layout(
                size: proxy.size,
                isCompactHeight: verticalSizeClass == .compact,
                fold: Self.bookFold(in: proxy)
            )
        }

        /// The fold of a foldable iPhone, which SwiftUI reports from iOS 27.1.
        private static func bookFold(in proxy: GeometryProxy) -> CGRect? {
            // Isolated: Catalyst has no folds.
            #if targetEnvironment(macCatalyst)
                return nil
            #else
                guard #available(iOS 27.1, *) else { return nil }
                let divisions = proxy.reservedRegions(kind: .division, options: .includeInactive).map {
                    Dashboard.Layout.Division(frame: $0.frame, isActive: $0.isActive)
                }
                return Dashboard.Layout.bookFold(in: divisions, width: proxy.size.width)
            #endif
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

        /// The tile UI tests find the fixed row by, as the cells were identified.
        private func fixedTileIdentifier(_ fixedTile: Dashboard.FixedTile) -> String? {
            switch fixedTile {
            case .promoOffer: AvailableTiles.promoOffer.accessibilityIdentifier
            case .message: AvailableTiles.messages.accessibilityIdentifier
            case .feedback: AvailableTiles.feedback.accessibilityIdentifier
            }
        }

        private var menuButton: some View {
            Button {
                store.send(.menuTapped)
            } label: {
                Image(asset: Asset.itemMenu)
            }
            .accessibilityLabel(L10n.Menu.Accessibility.item)
            .accessibilityIdentifier(A11y.Dashboard.menu)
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

    extension View {
        /// The tile rows carry the identifiers the UI tests find them by; messages has none, and an empty one
        /// would still show up in UI tests.
        @ViewBuilder
        fileprivate func dashboardRowIdentifier(_ identifier: String?) -> some View {
            if let identifier {
                accessibilityIdentifier(identifier)
            } else {
                self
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
                    connection: .preview,
                    emit: { _ in }
                )
            }
        }

        extension Dashboard.ConnectionDependencies {
            static var preview: Self {
                Self(
                    isLoggedIn: { true },
                    vpnStatus: { .disconnected },
                    isTrustedNetwork: { false },
                    connectedSince: { nil },
                    now: { Date() },
                    connectionUpdates: { AsyncStream { _ in } },
                    ticks: { AsyncStream { _ in } },
                    connect: { true },
                    disconnect: {},
                    displayedServer: {
                        Server(serial: "", name: "Automatic", country: "", hostname: "automatic", pingAddress: nil, regionIdentifier: "automatic", isAutomatic: true)
                    },
                    showsChangeLocationAlert: { false },
                    connectTo: { _ in },
                    disableAutomation: {},
                    reconnect: {},
                    reinstall: {},
                    settingsChanges: { AsyncStream { _ in } },
                    statusDidChange: { _ in },
                    refreshUsage: {},
                    wait: { _ in },
                    handleConnectionError: {},
                    updateWidget: { _ in },
                    tunnelStateChanges: { AsyncStream { _ in } },
                    saveWidgetConnectionDetails: {},
                    updateLiveActivity: {},
                    endLiveActivity: {},
                    widgetLoggedOut: {},
                    accountEvents: { AsyncStream { _ in } },
                    refreshAccount: {},
                    serverSelections: { AsyncStream { _ in } }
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
