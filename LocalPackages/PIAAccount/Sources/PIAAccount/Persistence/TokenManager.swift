import Foundation

/// Actor-based token manager with automatic refresh logic
actor TokenManager {
    private let keychain: KeychainStorage
    private let tokenRefreshThreshold: TimeInterval

    private static let apiTokenKey = "API_TOKEN_KEY"
    private static let vpnTokenKey = "VPN_TOKEN_KEY"

    /// Creates a new TokenManager
    /// - Parameters:
    ///   - keychainService: Service identifier for Keychain storage
    ///   - refreshThreshold: Number of days before expiration to trigger refresh (default: 21 days)
    init(
        keychainService: String = "account_keychain",
        refreshThreshold: TimeInterval = 21 * 24 * 60 * 60
    ) {
        self.keychain = KeychainStorage(service: keychainService)
        self.tokenRefreshThreshold = refreshThreshold
    }

    // MARK: - API Token Management

    /// Stores an API token response in the Keychain
    /// - Parameter response: The API token response to store
    /// - Throws: PIAAccountError if storage fails
    func storeAPIToken(_ response: APITokenResponse) throws {
        try keychain.set(response, forKey: Self.apiTokenKey)
    }

    // nonisolated so the synchronous token getters can read the Keychain.
    // Remove it once KM-19987 (AccountProvider) and KM-19989 (VPN profile) read tokens with await.
    /// Retrieves the stored API token response
    /// - Returns: The API token response, or nil if not stored
    /// - Throws: PIAAccountError if retrieval fails
    nonisolated func getAPIToken() throws -> APITokenResponse? {
        return try keychain.get(APITokenResponse.self, forKey: Self.apiTokenKey)
    }

    // nonisolated so the synchronous token getters can read the Keychain.
    // Remove it once KM-19987 (AccountProvider) and KM-19989 (VPN profile) read tokens with await.
    /// Gets the raw API token string (synchronous access)
    /// - Returns: The API token string, or nil if not stored
    nonisolated func getAPITokenString() throws -> String? {
        return try getAPIToken()?.apiToken
    }

    /// Checks if the API token needs refresh (< 21 days until expiration)
    /// - Returns: true if refresh is needed, false otherwise
    /// - Throws: PIAAccountError if token retrieval or date parsing fails
    func needsAPITokenRefresh() throws -> Bool {
        guard let tokenResponse = try getAPIToken() else {
            return false  // No token to refresh
        }

        do {
            let daysUntilExpiration = try tokenResponse.daysUntilExpiration()
            let thresholdDays = tokenRefreshThreshold / (24 * 60 * 60)
            return daysUntilExpiration < thresholdDays
        } catch {
            // If we can't parse the date, consider it needing refresh
            return true
        }
    }

    // MARK: - VPN Token Management

    /// Stores a VPN token response in the Keychain
    /// - Parameter response: The VPN token response to store
    /// - Throws: PIAAccountError if storage fails
    func storeVPNToken(_ response: VPNTokenResponse) throws {
        try keychain.set(response, forKey: Self.vpnTokenKey)
    }

    // nonisolated so the synchronous token getters can read the Keychain.
    // Remove it once KM-19987 (AccountProvider) and KM-19989 (VPN profile) read tokens with await.
    /// Retrieves the stored VPN token response
    /// - Returns: The VPN token response, or nil if not stored
    /// - Throws: PIAAccountError if retrieval fails
    nonisolated func getVPNTokenResponse() throws -> VPNTokenResponse? {
        return try keychain.get(VPNTokenResponse.self, forKey: Self.vpnTokenKey)
    }

    // nonisolated so the synchronous token getters can read the Keychain.
    // Remove it once KM-19987 (AccountProvider) and KM-19989 (VPN profile) read tokens with await.
    /// Gets the formatted VPN token string ("vpn_token_{username}:{password}")
    /// - Returns: The formatted VPN token, or nil if not stored
    /// - Throws: PIAAccountError if retrieval fails
    nonisolated func getVPNToken() throws -> String? {
        return try getVPNTokenResponse()?.formattedToken
    }

    /// Checks if the VPN token needs refresh (< 21 days until expiration or missing)
    /// - Returns: true if refresh is needed, false otherwise
    /// - Throws: PIAAccountError if token retrieval or date parsing fails
    func needsVPNTokenRefresh() throws -> Bool {
        guard let tokenResponse = try getVPNTokenResponse() else {
            return true  // No token = needs refresh
        }

        do {
            let daysUntilExpiration = try tokenResponse.daysUntilExpiration()
            let thresholdDays = tokenRefreshThreshold / (24 * 60 * 60)
            return daysUntilExpiration < thresholdDays
        } catch {
            // If we can't parse the date, consider it needing refresh
            return true
        }
    }

    // MARK: - Token Lifecycle

    /// Checks if both tokens need refresh
    /// - Returns: Tuple of (apiTokenNeedsRefresh, vpnTokenNeedsRefresh)
    /// - Throws: PIAAccountError if token retrieval or date parsing fails
    func needsTokenRefresh() throws -> (api: Bool, vpn: Bool) {
        let apiNeedsRefresh = try needsAPITokenRefresh()
        let vpnNeedsRefresh = try needsVPNTokenRefresh()
        return (apiNeedsRefresh, vpnNeedsRefresh)
    }

    // nonisolated so the synchronous cleanDatabase() can clear the tokens.
    // Remove it once KM-19987 makes AccountProvider, and cleanDatabase(), async.
    /// Clears all stored tokens from the Keychain
    /// - Throws: PIAAccountError if deletion fails
    nonisolated func clearAllTokens() throws {
        try keychain.delete(forKey: Self.apiTokenKey)
        try keychain.delete(forKey: Self.vpnTokenKey)
    }

    /// Checks if any tokens are stored
    /// - Returns: true if either API or VPN token exists
    /// - Throws: PIAAccountError if check fails
    func hasTokens() throws -> Bool {
        let hasAPI = try keychain.exists(forKey: Self.apiTokenKey)
        let hasVPN = try keychain.exists(forKey: Self.vpnTokenKey)
        return hasAPI || hasVPN
    }
}
