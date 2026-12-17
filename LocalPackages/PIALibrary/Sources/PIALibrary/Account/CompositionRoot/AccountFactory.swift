import Foundation

public enum AccountFactory {
    public static func makeGenerateQRLoginUseCase() -> GenerateQRLoginUseCaseType {
        GenerateQRLoginUseCase(networkClient: NetworkRequestFactory.maketNetworkRequestClient())
    }

    static func makeDefaultAccountProvider(with webServices: WebServices? = nil) -> DefaultAccountProvider {
        DefaultAccountProvider(
            apiTokenProvider: makeAPITokenProvider(),
            vpnTokenProvider: makeVpnTokenProvider())
    }

    static func makeRefreshAPITokenUseCase() -> RefreshAPITokenUseCaseType {
        RefreshAPITokenUseCase(apiTokenProvider: makeAPITokenProvider(), networkClient: NetworkRequestFactory.maketNetworkRequestClient())
    }

    static func makeRefreshVpnTokenUseCase() -> RefreshVpnTokenUseCaseType {
        RefreshVpnTokenUseCase(vpnTokenProvider: makeVpnTokenProvider(), networkClient: NetworkRequestFactory.maketNetworkRequestClient())

    }

    static func makeAPITokenProvider() -> APITokenProviderType {
        apitokenProviderShared
    }

    static func makeVpnTokenProvider() -> VpnTokenProviderType {
        vpnTokenProviderShared
    }

    static func makeRefreshAuthTokensChecker() -> RefreshAuthTokensCheckerType {
        refreshAuthTokensCheckerShared
    }
}

// MARK: - Private

private extension AccountFactory {

    static let apitokenProviderShared: APITokenProviderType = {
        APITokenProvider(keychainStore: makeSecureStore(), tokenSerializer: makeAuthTokenSerializer())
    }()

    static let vpnTokenProviderShared: VpnTokenProviderType = {
        VpnTokenProvider(keychainStore: makeSecureStore(), tokenSerializer: makeAuthTokenSerializer())
    }()

    static let secureStoreShared: SecureStore = {
        KeychainStore(team: Client.Configuration.teamId, group: Client.Configuration.appGroup)
    }()

    static let refreshAuthTokensCheckerShared: RefreshAuthTokensCheckerType = {
        RefreshAuthTokensChecker(apiTokenProvider: makeAPITokenProvider(), vpnTokenProvier: makeVpnTokenProvider(), refreshAPITokenUseCase: makeRefreshAPITokenUseCase(), refreshVpnTokenUseCase: makeRefreshVpnTokenUseCase())
    }()

    static func makeSecureStore() -> SecureStore {
        secureStoreShared
    }

    static func makeAuthTokenSerializer() -> AuthTokenSerializerType {
        AuthTokenSerializer()
    }

}
