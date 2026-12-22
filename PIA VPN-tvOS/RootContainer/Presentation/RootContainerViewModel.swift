import Combine
import Foundation
import PIALibrary
import SwiftUI

private let log = PIALogger.logger(for: RootContainerViewModel.self)

class RootContainerViewModel: ObservableObject {
    enum State {
        case splash
        case platformSDKMigration
        case notActivated
        case activatedNotOnboarded
        case activated
        case expired
    }

    @Published var state: State = .splash
    @Published internal var isBootstrapped: Bool = false

    private let accountProvider: AccountProvider
    private let notificationCenter: NotificationCenterType
    private let vpnConfigurationAvailability: VPNConfigurationAvailabilityType
    private let connectionStatsPermissonType: ConnectionStatsPermissonType
    private let bootstrap: BootstraperType
    private let userAuthenticationStatusMonitor: UserAuthenticationStatusMonitorType
    private let refreshLatencyUseCase: RefreshServersLatencyUseCaseType
    private let platformSDKMigration: PlatformSDKMigrationUseCaseType

    private let appRouter: AppRouterType
    private var cancellables = Set<AnyCancellable>()

    init(accountProvider: AccountProvider, notificationCenter: NotificationCenterType = NotificationCenter.default, vpnConfigurationAvailability: VPNConfigurationAvailabilityType, connectionStatsPermissonType: ConnectionStatsPermissonType, bootstrap: BootstraperType, userAuthenticationStatusMonitor: UserAuthenticationStatusMonitorType, appRouter: AppRouterType, refreshLatencyUseCase: RefreshServersLatencyUseCaseType, platformSDKMigration: PlatformSDKMigrationUseCaseType) {

        self.accountProvider = accountProvider
        self.notificationCenter = notificationCenter
        self.vpnConfigurationAvailability = vpnConfigurationAvailability
        self.connectionStatsPermissonType = connectionStatsPermissonType
        self.bootstrap = bootstrap
        self.userAuthenticationStatusMonitor = userAuthenticationStatusMonitor
        self.appRouter = appRouter
        self.refreshLatencyUseCase = refreshLatencyUseCase
        self.platformSDKMigration = platformSDKMigration

        subscribeToAccountUpdates()
        setup()
    }

    /// The migration check that decides between the migration screen and bootstrapping. Tests await it.
    private(set) var migrationCheckTask: Task<Void, Never>?

    private func setup() {
        migrationCheckTask = Task { @MainActor [weak self, platformSDKMigration] in
            let shouldConfirm = await platformSDKMigration.shouldConfirmMigration()
            guard let self else { return }

            guard shouldConfirm else {
                self.bootstrapApp()
                return
            }

            log.info("App state: platformSDKMigration")
            self.state = .platformSDKMigration
        }
    }

    func confirmPlatformSDKMigration() {
        platformSDKMigration.confirmMigration()
        bootstrapApp()
    }

    /// Bootstrapping awaits wiping a previous install's account, so it runs in this task. Tests await it.
    private(set) var bootstrapTask: Task<Void, Never>?

    private func bootstrapApp() {
        guard !isBootstrapped, bootstrapTask == nil else { return }

        bootstrapTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await bootstrap()
            isBootstrapped = true
            updateState(isLoggedIn: accountProvider.isLoggedIn, isExpired: accountProvider.isExpired)
        }
    }

    private func handleExpiredState(isLoggedIn: Bool) {
        if isLoggedIn {
            log.info("Account expired, navigating to expired state")
            appRouter.goBackToRoot()
            state = .expired
        } else {
            state = .notActivated
        }
    }

    private func updateState(isLoggedIn: Bool, isExpired: Bool) {
        guard isBootstrapped else {
            return
        }

        guard !isExpired else {
            handleExpiredState(isLoggedIn: isLoggedIn)
            return
        }

        let onBoardingVpnProfileInstalled = vpnConfigurationAvailability.get()
        let shouldShowconnectionStatsPermisson = connectionStatsPermissonType.get() == nil
        switch (isLoggedIn, onBoardingVpnProfileInstalled) {
        // logged in, vpn profile installed
        case (true, true):
            log.info("App state: activated")
            state = .activated
        // logged in, vpn profile not installed
        case (true, false):
            log.info("App state: activatedNotOnboarded")
            state = .activatedNotOnboarded
            if shouldShowconnectionStatsPermisson {
                appRouter.goBackToRoot()
                appRouter.navigate(to: OnboardingDestinations.connectionstats)
            } else {
                appRouter.navigate(to: OnboardingDestinations.installVPNProfile)
            }
        // not logged in, any
        case (false, _):
            log.info("App state: notActivated")
            state = .notActivated
            appRouter.goBackToRoot()
        }
    }

    deinit {
        notificationCenter.removeObserver(self)
    }
}

// MARK: - Scene Active

extension RootContainerViewModel {
    func sceneDidBecomeActive() async {
        // Refresh the servers latency every time the app comes to the foreground
        // and the user is activated
        guard state == .activated || state == .activatedNotOnboarded else { return }
        // Wait 2s to let the Vpn Status notify its latest state
        try? await Task.sleep(for: .seconds(2))
        self.refreshLatencyUseCase()
    }

    func sceneDidBecomeInActive() {
        refreshLatencyUseCase.stop()
    }
}

// Combine subscriptions

extension RootContainerViewModel {
    private func subscribeToAccountUpdates() {
        userAuthenticationStatusMonitor.getStatus().sink { [self] status in
            self.updateState(isLoggedIn: status == .loggedIn, isExpired: accountProvider.isExpired)
        }.store(in: &cancellables)

        notificationCenter.addObserver(
            self,
            selector: #selector(didInstallVPNProfile),
            name: .DidInstallVPNProfile,
            object: nil)
    }

    @objc private func didInstallVPNProfile() {
        updateState(isLoggedIn: accountProvider.isLoggedIn, isExpired: accountProvider.isExpired)
    }
}
