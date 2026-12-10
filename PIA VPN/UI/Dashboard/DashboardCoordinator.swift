//
//  DashboardCoordinator.swift
//  PIA VPN
//
//  Created on 09/12/26.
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

import ActivityKit
import Combine
import CoreArchitecture
import PIAAssetsMobile
import PIADashboard
import PIALibrary
import PIALocalizations
import UIKit
import WidgetKit

/// Owns the SwiftUI dashboard: creates `DashboardView` with its live dependencies, hosts it in
/// `navigationController`, and decides what each of its outputs, and each route from the side menu, home
/// screen shortcuts and in-app messages, opens. Reports the account logging out upward.
@MainActor
final class DashboardCoordinator: @MainActor FlowCoordinator, DashboardRouting {
    enum Output {
        /// The account logged out, or the dashboard appeared logged out: the login screen comes next.
        case loggedOut
    }

    let navigationController = UINavigationController()
    private let subject = PassthroughSubject<Output, Never>()
    private weak var host: DashboardHostingController?
    /// Where servers picked in the region list go to the store, which asks before connecting as it does for
    /// a tile's. A new stream each time the dashboard appears.
    private var serverSelections: AsyncStream<Server>.Continuation?
    private var isShowingAddEmail = false
    /// Set when the server answered that the account is unauthorized; the login screen explains it once
    /// the dashboard has reported logging out.
    private var isUnauthorized = false
    private var unauthorizedSubscription: AnyCancellable?

    var output: AnyPublisher<Output, Never> { subject.eraseToAnyPublisher() }

    var presenter: UIViewController { host ?? navigationController }

    func start() {
        let view = makeDashboardView()
        let host = DashboardHostingController(rootView: view)
        host.onWillAppear = { [weak self] in self?.willAppear() }
        host.onDidAppear = { [weak self] in self?.didAppear() }
        navigationController.setViewControllers([host], animated: false)
        self.host = host
        unauthorizedSubscription = NotificationCenter.default
            .publisher(for: .PIAUnauthorized)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.isUnauthorized = true } }
    }

    /// Reports the account logged out. When the server had refused it, the login screen that follows says why.
    private func reportLoggedOut() {
        subject.send(.loggedOut)
        if isUnauthorized {
            Macros.displayImageNote(withImage: Asset.iconWarning.image, message: L10n.Account.unauthorized)
            isUnauthorized = false
        }
    }

    // MARK: Appearance

    private func willAppear() {
        AppPreferences.shared.wasLaunched = true
        guard Client.providers.accountProvider.isLoggedIn else {
            reportLoggedOut()
            return
        }
        NotificationPermission.request()
        PromoOfferBannerState.shared.checkEligibilityIfNeeded()
        checkTVOSTokenToBind()
    }

    private func didAppear() {
        guard Client.providers.accountProvider.isLoggedIn else { return }

        // Right after a login the VPN permission comes first; the rest waits for the next appearance.
        if TransientState.shouldRequestVPNPermission {
            TransientState.shouldRequestVPNPermission = false
            let coordinator = VPNPermissionCoordinator(presenter: presenter)
            Task { await coordinator.startAsync() }
            return
        }

        if TransientState.shouldDisplayRegionPicker {
            TransientState.shouldDisplayRegionPicker = false
            selectRegion(animated: false)
        }

        if Self.accountNeedsEmail() {
            showAddEmail()
        }
    }

    // MARK: DashboardRouting

    func selectRegion(animated: Bool) {
        dismissPresented { [weak self] in
            guard let self else { return }
            let coordinator = RegionSelectionCoordinator(presenter: presenter, animated: animated)
            Task { [weak self] in
                guard let server = await coordinator.startAsync() else { return }
                self?.serverSelections?.yield(server)
            }
        }
    }

    func openSettings() {
        dismissPresented { [weak self] in
            guard let self else { return }
            let coordinator = SettingsCoordinator(presenter: presenter)
            Task { await coordinator.startAsync() }
        }
    }

    func openAccount() {
        dismissPresented { [weak self] in
            guard let self else { return }
            let coordinator = AccountDetailsCoordinator(presenter: presenter)
            Task { await coordinator.startAsync() }
        }
    }

    func openDedicatedIp() {
        let coordinator = DedicatedIPCoordinator(presenter: presenter)
        Task { await coordinator.startAsync() }
    }

    func openAbout() {
        let coordinator = AboutCoordinator(presenter: presenter)
        Task { await coordinator.startAsync() }
    }

    func showLoadingAnimation() {
        host?.showLoadingAnimation()
    }

    func hideLoadingAnimation() {
        host?.hideLoadingAnimation()
    }

    func dismissPresented() {
        dismissPresented {}
    }

    // MARK: Outputs

    private func handle(_ output: Dashboard.Output) {
        switch output {
        case .toggleMenu:
            toggleMenu()
        case .showRegionList:
            selectRegion(animated: true)
        case .showPromoOfferDetails:
            PromoOfferSheetHostingController.present(from: presenter)
        case .showAddEmail:
            showAddEmail()
        case .showLogin:
            reportLoggedOut()
        case .quickSettings(.killSwitchChanged(let isEnabled)):
            showQuickSettingBanner(
                isEnabled ? L10n.Tiles.Quicksettings.Killswitch.enabled : L10n.Tiles.Quicksettings.Killswitch.disabled,
                image: isEnabled ? Asset.Piax.Global.killswitchActive.image : Asset.Piax.Global.killswitchInactive.image,
                isEnabled: isEnabled
            )
        case .quickSettings(.automationChanged(let isEnabled)):
            showQuickSettingBanner(
                isEnabled ? L10n.Tiles.Quicksettings.Automation.enabled : L10n.Tiles.Quicksettings.Automation.disabled,
                image: isEnabled ? Asset.Piax.Global.nmtActive.image : Asset.Piax.Global.nmtInactive.image,
                isEnabled: isEnabled
            )
        }
    }

    private func showQuickSettingBanner(_ message: String, image: UIImage, isEnabled: Bool) {
        if isEnabled {
            Macros.displaySuccessImageNote(withImage: image, message: message)
        } else {
            Macros.displayWarningImageNote(withImage: image, message: message)
        }
    }

    /// The store asks on every account refresh, so a screen already on display is not shown again.
    private func showAddEmail() {
        guard !isShowingAddEmail else { return }
        isShowingAddEmail = true
        let coordinator = AddEmailCoordinator(presenter: presenter)
        Task { [weak self] in
            await coordinator.startAsync()
            self?.isShowingAddEmail = false
        }
    }

    private func checkTVOSTokenToBind() {
        guard Client.providers.accountProvider.apiToken != nil, let token = Client.configuration.tvOSBindToken else { return }
        let coordinator = ValidateQRLoginCoordinator(presenter: presenter, qrToken: token)
        Task { await coordinator.startAsync() }
    }

    /// Ends the previous stream: the store listens to one at a time.
    private func makeServerSelections() -> AsyncStream<Server> {
        serverSelections?.finish()
        let (stream, continuation) = AsyncStream.makeStream(of: Server.self)
        serverSelections = continuation
        return stream
    }

    private func toggleMenu() {
        guard let split = navigationController.splitViewController else { return }
        if split.displayMode == .secondaryOnly {
            split.show(.primary)
        } else {
            split.hide(.primary)
        }
    }

    private func dismissPresented(then completion: @escaping () -> Void) {
        if presenter.presentedViewController != nil {
            presenter.dismiss(animated: false, completion: completion)
        } else {
            completion()
        }
    }

    private static func accountNeedsEmail() -> Bool {
        let accountProvider = Client.providers.accountProvider
        guard accountProvider.isLoggedIn, let info = accountProvider.currentUser?.info else { return false }
        return info.email?.isEmpty ?? true
    }
}

// MARK: - Dashboard view

extension DashboardCoordinator {

    private func makeDashboardView() -> DashboardView {
        DashboardView(
            dependencies: .live(
                tileProvider: Client.providers.tileProvider,
                feedback: Dashboard.Feedback(
                    isDue: { RatingManager.shared.shouldShowFeedbackTile() },
                    ratePositive: { RatingManager.shared.handlePositiveRating() },
                    rateNegative: { RatingManager.shared.handleNegativeRating() },
                    dismiss: { RatingManager.shared.handleFeedbackDismiss() }
                ),
                promoOffer: Dashboard.PromoOffer(
                    current: {
                        let state = PromoOfferBannerState.shared
                        return state.shouldShowBanner ? state.bannerData : nil
                    },
                    dismiss: { PromoOfferBannerState.shared.dismiss() }
                ),
                messages: Dashboard.Messages(
                    current: {
                        guard let message = MessagesManager.shared.availableMessage() else { return nil }
                        return Dashboard.Message(
                            text: message.localisedMessage(),
                            link: message.linkMessage == nil ? nil : message.localisedLink(),
                            level: message.level == .api ? .api : .system
                        )
                    },
                    open: { MessagesManager.shared.availableMessage()?.executeAction() },
                    dismiss: {
                        guard let message = MessagesManager.shared.availableMessage() else { return }
                        MessagesManager.shared.dismiss(message: message.id)
                    }
                ),
                favorites: RegionsSelectionFactory.makeFavoriteRegionUseCase,
                showGeoServers: { AppPreferences.shared.showGeoServers },
                dedicatedIPs: { AppPreferences.shared.dedicatedTokenIPReleation },
                appConnection: Dashboard.AppConnection(
                    isTrustedNetwork: { TrustedNetworkUtils.isTrustedNetwork },
                    displayedServer: { Client.preferences.displayedServer },
                    selectServer: { Client.preferences.displayedServer = $0 },
                    verifyAccountInfo: {
                        let threeHours: TimeInterval = 10800
                        AccountInformationAvailabilityFactory.makeAccountInformationAvailabilityVerifier()
                            .verifyAccountInformationAvailabity(after: threeHours, completion: nil)
                    },
                    handleConnectionError: { RatingManager.shared.handleConnectionError() },
                    statusChanged: { status in
                        AppPreferences.shared.lastVPNConnectionStatus = status
                        if status == .connected {
                            Macros.removeStickyNote()
                        }
                    },
                    serverSelections: { [weak self] in self?.makeServerSelections() ?? AsyncStream { $0.finish() } }
                ),
                widgets: Dashboard.Widgets(
                    update: { status in
                        if let status {
                            AppPreferences.shared.todayWidgetVpnStatus = status.rawValue
                            AppPreferences.shared.todayWidgetButtonTitle = status == .disconnected ? L10n.Shortcuts.connect : L10n.Shortcuts.disconnect
                        }
                        _ = WidgetConnectionDetails.current.save()
                        Self.reloadWidget()
                    },
                    saveConnectionDetails: {
                        if WidgetConnectionDetails.current.save() {
                            Self.reloadWidget()
                        }
                    },
                    loggedOut: {
                        AppPreferences.shared.todayWidgetVpnStatus = nil
                        AppPreferences.shared.todayWidgetButtonTitle = L10n.Today.Widget.login
                    },
                    updateLiveActivity: { await Self.updateLiveActivity() },
                    endLiveActivity: { await Self.endLiveActivity() }
                ),
                emit: { [weak self] in self?.handle($0) }
            ),
            onHeaderChange: { [weak self] in self?.host?.apply($0) }
        )
    }

    private static func reloadWidget() {
        WidgetCenter.shared.reloadTimelines(ofKind: "PIAWidget")
    }

    private static func updateLiveActivity() async {
        #if !targetEnvironment(macCatalyst)
            guard #available(iOS 16.2, *), let manager = AppDelegate.delegate().liveActivityManager else { return }
            let vpnProvider = Client.providers.vpnProvider
            let server = Client.preferences.displayedServer
            let state = PIAConnectionAttributes.ContentState(
                connected: vpnProvider.isVPNConnected,
                regionName: server.name,
                regionCountryCode: server.country,
                vpnProtocol: vpnProvider.currentVPNType.vpnProtocol
            )
            await manager.startLiveActivity(with: state)
        #endif
    }

    private static func endLiveActivity() async {
        #if !targetEnvironment(macCatalyst)
            guard #available(iOS 16.2, *), let manager = AppDelegate.delegate().liveActivityManager else { return }
            await manager.endLiveActivities()
        #endif
    }
}
