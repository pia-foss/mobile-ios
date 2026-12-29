import Foundation
import PIABase

/// Main implementation of PIAAccountAPI
public actor PIAAccountClient: PIAAccountAPI {
    private let endpointManager: EndpointManager
    private let tokenManager: TokenManager
    private let userAgent: String

    /// Deprecated: Unsafe storage for backwards-compatible sync token access
    /// Remove this when migrating to async API
    nonisolated(unsafe) private static var _cachedApiToken: String?
    nonisolated(unsafe) private static var _cachedVpnToken: String?

    /// Creates a new account client
    internal init(
        endpointProvider: PIAAccountEndpointProvider,
        certificate: String?,
        userAgent: String,
        tokenManager: TokenManager = TokenManager()
    ) {
        self.endpointManager = EndpointManager(
            endpointProvider: endpointProvider,
            certificate: certificate,
            userAgent: userAgent
        )
        self.tokenManager = tokenManager
        self.userAgent = userAgent
    }

    // MARK: - Token Access

    public var apiToken: String? {
        get async {
            let token = try? tokenManager.getAPITokenString()
            Self._cachedApiToken = token
            return token
        }
    }

    public var vpnToken: String? {
        get async {
            let token = try? tokenManager.getVPNToken()
            Self._cachedVpnToken = token
            return token
        }
    }

    // Falls back to the Keychain when the cache is empty, as after a cold launch. Delete this getter
    // and the static token cache once KM-19987 (AccountProvider) and KM-19989 (VPN profile) read
    // tokens with await.
    /// Deprecated: Use async apiToken property instead
    @available(*, deprecated, message: "Use async apiToken property instead")
    public nonisolated var syncApiToken: String? {
        Self._cachedApiToken ?? (try? tokenManager.getAPITokenString())
    }

    // Falls back to the Keychain when the cache is empty, as after a cold launch. Delete this getter
    // and the static token cache once KM-19987 (AccountProvider) and KM-19989 (VPN profile) read
    // tokens with await.
    /// Deprecated: Use async vpnToken property instead
    @available(*, deprecated, message: "Use async vpnToken property instead")
    public nonisolated var syncVpnToken: String? {
        Self._cachedVpnToken ?? (try? tokenManager.getVPNToken())
    }
    private func updateTokenCache() async {
        let apiToken = try? tokenManager.getAPITokenString()
        let vpnToken = try? tokenManager.getVPNToken()
        Self._cachedApiToken = apiToken
        Self._cachedVpnToken = vpnToken
    }

    // nonisolated so the synchronous cleanDatabase() can clear the tokens.
    // Remove it once KM-19987 makes AccountProvider, and cleanDatabase(), async.
    /// Clears the token cache - called after logout
    private nonisolated func clearTokenCache() {
        Self._cachedApiToken = nil
        Self._cachedVpnToken = nil
    }

    // MARK: - Authentication

    public func loginWithCredentials(username: String, password: String) async throws {
        let bodyData = try JSONEncoder.piaCodable.encode([
            "username": username,
            "password": password
        ])

        // Request API token
        let apiTokenResponse: APITokenResponse = try await endpointManager.executeWithFailover(
            path: .login,
            method: .post,
            bodyType: .json(bodyData)
        )

        // Store API token
        try await tokenManager.storeAPIToken(apiTokenResponse)

        // Request VPN token
        try await refreshVPNToken()
    }

    public func loginWithReceipt(receipt: JWS) async throws {
        let payload = LoginRestorePurchasePayload(receipt: receipt)
        let bodyData = try JSONEncoder.piaCodable.encode(payload)

        // Request API token
        let apiTokenResponse: APITokenResponse = try await endpointManager.executeWithFailover(
            path: .login,
            method: .post,
            bodyType: .json(bodyData)
        )

        // Store API token
        try await tokenManager.storeAPIToken(apiTokenResponse)

        // Request VPN token
        try await refreshVPNToken()
    }

    public func loginLink(email: String) async throws {
        let formParams = ["email": email]

        try await endpointManager.executeVoidWithFailover(
            path: .loginLink,
            method: .post,
            bodyType: .formEncoded(formParams)
        )
    }

    public func migrateApiToken(apiToken: String) async throws {
        // Use "Token" authorization header (matching Kotlin Account.kt line 1726)
        let headers = ["Authorization": "Token \(apiToken)"]

        let apiTokenResponse: APITokenResponse = try await endpointManager.executeWithFailover(
            path: .refreshAPIToken,
            method: .post,
            headers: headers
        )

        try await tokenManager.storeAPIToken(apiTokenResponse)
        try await refreshVPNToken()
    }

    // nonisolated so the synchronous cleanDatabase() can clear the tokens.
    // Remove it once KM-19987 makes AccountProvider, and cleanDatabase(), async.
    public nonisolated func clearTokens() {
        try? tokenManager.clearAllTokens()
        clearTokenCache()
    }

    public func logout() async throws {
        // Get API token for logout request
        guard let apiToken = try tokenManager.getAPITokenString() else {
            // No token to logout - just clear local storage
            try tokenManager.clearAllTokens()
            return
        }

        // Send logout request
        let headers = ["Authorization": "Token \(apiToken)"]

        try? await endpointManager.executeVoidWithFailover(
            path: .logout,
            method: .post,
            headers: headers
        )

        // Clear tokens regardless of logout request result
        try tokenManager.clearAllTokens()
    }

    public func fetchLoginQR() async throws -> API.LoginQRToken {
        try await endpointManager.executeWithFailover(
            path: .generateLoginToken,
            method: .post,
            headers: ["accept": "application/json"]
        )
    }

    public func validateLoginQR(qrToken: String) async throws -> String {
        // Validate QR token by sending it as Bearer token (matching Kotlin IOSAccount.kt line 161)
        let headers = [
            "Authorization": "Bearer \(qrToken)",
            "accept": "application/json"
        ]

        // Request validates the QR token and returns an API token
        let apiTokenResponse: APITokenResponse = try await endpointManager.executeWithFailover(
            path: .validateQR,
            method: .post,
            headers: headers
        )

        // Return the API token (do NOT persist tokens - matching Kotlin behavior lines 172-173)
        return apiTokenResponse.apiToken
    }

    public func bindLoginQR(qrToken: String) async throws {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        // The bind endpoint authenticates with a Bearer API token
        let headers = [
            "Authorization": "Bearer \(apiToken)",
            "accept": "application/json"
        ]
        let bodyData = try JSONEncoder.piaCodable.encode(BindLoginTokenRequest(loginToken: qrToken))

        try await endpointManager.executeVoidWithFailover(
            path: .bindLoginToken,
            method: .post,
            bodyType: .json(bodyData),
            headers: headers
        )
    }

    // MARK: - Account Management

    public func accountDetails() async throws -> AccountInformation {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        let headers = ["Authorization": "Token \(apiToken)"]

        return try await endpointManager.executeWithFailover(
            path: .accountDetails,
            method: .get,
            headers: headers
        )
    }

    public func deleteAccount() async throws {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        let headers = ["Authorization": "Token \(apiToken)"]

        try await endpointManager.executeVoidWithFailover(
            path: .deleteAccount,
            method: .delete,
            headers: headers
        )

        // Clear tokens after account deletion
        try tokenManager.clearAllTokens()
    }

    public func geo(requestTimeoutMillis: UInt) async throws -> GeoInformation {
        return try await endpointManager.executeWithFailover(
            path: .geo,
            method: .get,
            timeout: timeoutInterval(forMillis: requestTimeoutMillis)
        )
    }

    // MARK: - Email Management

    public func setEmail(email: String, resetPassword: Bool) async throws -> String? {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        let headers = ["Authorization": "Token \(apiToken)"]
        let formParams = [
            "email": email,
            "reset_password": resetPassword ? "true" : "false"
        ]

        let response: SetEmailInformation = try await endpointManager.executeWithFailover(
            path: .setEmail,
            method: .post,
            bodyType: .formEncoded(formParams),
            headers: headers
        )

        return response.password
    }

    // MARK: - Dedicated IP

    public func supportedDedicatedIPCountries() async throws -> DipCountriesResponse {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        let headers = ["Authorization": "Token \(apiToken)"]

        return try await endpointManager.executeWithFailover(
            path: .supportedDedicatedIPCountries,
            method: .get,
            headers: headers
        )
    }

    public func getDedicatedIP(countryCode: String, regionName: String) async throws -> DedicatedIPTokenDetails {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        let headers = ["Authorization": "Token \(apiToken)"]
        let requestBody = GetDedicatedIPTokenRequest(countryCode: countryCode, region: regionName)
        let bodyData = try JSONEncoder.piaCodable.encode(requestBody)

        return try await endpointManager.executeWithFailover(
            path: .getDedicatedIP,
            method: .post,
            bodyType: .json(bodyData),
            headers: headers
        )
    }

    public func redeemDedicatedIPs(dipTokens: [String]) async throws -> [DedicatedIPInformation] {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        // Use Token authorization header (matching Kotlin Account.kt line 836)
        let headers = ["Authorization": "Token \(apiToken)"]
        let bodyData = try JSONEncoder.piaCodable.encode(["tokens": dipTokens])

        return try await endpointManager.executeWithFailover(
            path: .dedicatedIP,
            method: .post,
            bodyType: .json(bodyData),
            headers: headers,
            timeout: 10
        )
    }

    public func renewDedicatedIP(ipToken: String) async throws {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        let headers = ["Authorization": "Token \(apiToken)"]
        let bodyData = try JSONEncoder.piaCodable.encode(["token": ipToken])

        try await endpointManager.executeVoidWithFailover(
            path: .renewDedicatedIP,
            method: .post,
            bodyType: .json(bodyData),
            headers: headers,
            timeout: 10
        )
    }

    // MARK: - Subscriptions (iOS)

    public func subscriptions(receipt: JWS?) async throws -> IOSSubscriptionInformation {
        try await refreshTokensIfNeeded()

        var headers: [String: String] = [:]
        var method: RequestBuilder.HTTPMethod = .get
        var bodyType: RequestBuilder.BodyType? = nil

        // when logged in, send POST to the endpoint
        if let apiToken = try tokenManager.getAPITokenString() {
            headers = ["Authorization": "Token \(apiToken)"]
            method = .post
            if let receipt = receipt {
                let payload = LoginRestorePurchasePayload(receipt: receipt)
                let data = try JSONEncoder.piaCodable.encode(payload)
                bodyType = .json(data)
            }
        }

        return try await endpointManager.executeWithFailover(
            path: .iosSubscriptions,
            method: method,
            bodyType: bodyType,
            headers: headers,
            queryParameters: ["type": "subscription"],
            timeout: TimeInterval(4)
        )
    }

    // MARK: - Payment (iOS)

    public func payment(username: String, password: String, information: IOSPaymentInformation) async throws {
        let formParams = [
            "username": username,
            "password": password
        ]

        // Encode payment information to JSON, then combine with form params
        let bodyData = try JSONEncoder.piaCodable.encode(information)
        guard let bodyDict = try JSONSerialization.jsonObject(with: bodyData) as? [String: Any] else {
            throw PIAAccountError.encodingFailed(
                NSError(domain: "PIAAccount", code: 0, userInfo: [NSLocalizedDescriptionKey: "Failed to serialize payment information"])
            )
        }

        var combinedParams = formParams
        for (key, value) in bodyDict {
            combinedParams[key] = "\(value)"
        }

        try await endpointManager.executeVoidWithFailover(
            path: .iosPayment,
            method: .post,
            bodyType: .formEncoded(combinedParams)
        )
    }

    // MARK: - Sign Up

    public func signUp(information: IOSSignupInformation) async throws -> VpnSignUpInformation {
        let bodyData = try JSONEncoder.piaCodable.encode(information)

        let response: VpnSignUpInformation = try await endpointManager.executeWithFailover(
            path: .signup,
            method: .post,
            bodyType: .json(bodyData)
        )

        let tokenResponse = APITokenResponse(apiToken: response.apiToken, expiresAt: response.expiresAt)
        // Store API token
        try await tokenManager.storeAPIToken(tokenResponse)
        // Request VPN token
        try await refreshVPNToken()

        return response
    }

    // MARK: - Apple Promotional Offers

    public func promoOffersEligibility(
        receipt: JWS,
        country: String?
    ) async throws -> PromoOffersEligibilityResponse {
        let payload = PromoOffersEligibilityRequest(receipt: receipt, country: country)
        let bodyData = try JSONEncoder.piaCodable.encode(payload)

        return try await endpointManager.executeWithFailover(
            path: .promoOffersEligibility,
            method: .post,
            bodyType: .json(bodyData)
        )
    }

    public func promoOffersSign(
        receipt: JWS,
        productIdentifier: String,
        offerIdentifier: String,
        appAccountToken: UUID,
        country: String?
    ) async throws -> PromoOffersSignResponse {
        let payload = PromoOffersSignRequest(
            receipt: receipt,
            productIdentifier: productIdentifier,
            offerIdentifier: offerIdentifier,
            appAccountToken: appAccountToken,
            country: country
        )
        let bodyData = try JSONEncoder.piaCodable.encode(payload)

        return try await endpointManager.executeWithFailover(
            path: .promoOffersSign,
            method: .post,
            bodyType: .json(bodyData)
        )
    }

    // MARK: - Social

    public func sendInvite(email: String, name: String) async throws {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        let headers = ["Authorization": "Token \(apiToken)"]
        let formParams = [
            "invitee_email": email,
            "invitee_name": name
        ]

        try await endpointManager.executeVoidWithFailover(
            path: .invites,
            method: .post,
            bodyType: .formEncoded(formParams),
            headers: headers
        )
    }

    public func invitesDetails() async throws -> InvitesDetailsInformation {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        let headers = ["Authorization": "Token \(apiToken)"]

        return try await endpointManager.executeWithFailover(
            path: .invites,
            method: .get,
            headers: headers
        )
    }

    // MARK: - Promotions

    public func redeem(email: String, code: String) async throws -> RedeemInformation {
        let formParams = [
            "email": email,
            "code": code
        ]

        return try await endpointManager.executeWithFailover(
            path: .redeem,
            method: .post,
            bodyType: .formEncoded(formParams)
        )
    }

    // MARK: - Feature Management

    public func message(appVersion: String) async throws -> MessageInformation {
        try await refreshTokensIfNeeded()

        guard let apiToken = try tokenManager.getAPITokenString() else {
            throw PIAAccountError.unauthorized()
        }

        // Use Token authorization header (matching Kotlin Account.kt line 1506)
        let headers = ["Authorization": "Token \(apiToken)"]

        // Use query parameters (matching Kotlin Account.kt line 1507-1508)
        let queryParams = [
            "client": "ios",
            "version": appVersion
        ]

        return try await endpointManager.executeWithFailover(
            path: .messages,
            method: .get,
            headers: headers,
            queryParameters: queryParams
        )
    }

    public func featureFlags() async throws -> FeatureFlagsInformation {
        try await refreshTokensIfNeeded()

        return try await endpointManager.executeWithFailover(
            path: .iosFeatureFlag,
            method: .get
        )
    }

    // MARK: - Token Refresh Logic

    private func refreshTokensIfNeeded() async throws {
        let (apiNeedsRefresh, vpnNeedsRefresh) = try await tokenManager.needsTokenRefresh()

        if apiNeedsRefresh {
            try await refreshAPIToken()
        }

        if vpnNeedsRefresh {
            try await refreshVPNToken()
        }
    }

    private func refreshAPIToken() async throws {
        guard let currentAPIToken = try tokenManager.getAPITokenString() else {
            return
        }

        let headers = ["Authorization": "Bearer \(currentAPIToken)"]

        let newTokenResponse: APITokenResponse = try await endpointManager.executeWithFailover(
            path: .refreshAPIToken,
            method: .get,
            headers: headers
        )

        try await tokenManager.storeAPIToken(newTokenResponse)
    }

    private func refreshVPNToken() async throws {
        guard let apiToken = try tokenManager.getAPITokenString() else {
            return
        }

        let headers = ["Authorization": "Token \(apiToken)"]

        let vpnTokenResponse: VPNTokenResponse = try await endpointManager.executeWithFailover(
            path: .vpnToken,
            method: .post,
            headers: headers
        )

        try await tokenManager.storeVPNToken(vpnTokenResponse)
    }

    private func timeoutInterval(forMillis millis: UInt) -> TimeInterval? {
        millis > 0 ? TimeInterval(millis) / 1000 : nil
    }
}
