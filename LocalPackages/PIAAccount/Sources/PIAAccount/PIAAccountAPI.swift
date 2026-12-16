import Foundation
import PIABase

/// Main API protocol for PIA Account operations.
///
/// This protocol defines all account management operations for Private Internet Access,
/// including authentication, account management, subscriptions, and feature access.
///
/// ## Token Management
///
/// After successful login, API and VPN tokens are securely stored in the Keychain and
/// cached for synchronous access via the `apiToken` and `vpnToken` properties.
///
/// Tokens are automatically refreshed when they expire within 21 days, ensuring
/// uninterrupted service. All authenticated requests check token expiration and
/// refresh if needed before making API calls.
///
/// ## Threading
///
/// All async methods are safe to call from any thread. The token cache properties
/// (`apiToken`, `vpnToken`) use thread-safe access and can be read from any queue.
///
/// ## Error Handling
///
/// All methods that can fail throw `PIAAccountError`, which includes:
/// - HTTP status codes (401 = unauthorized, 500 = server error, etc.)
/// - Network failures (600+)
/// - Custom error messages from the API when available
///
/// For operations that try multiple endpoints, `PIAMultipleErrors` aggregates
/// all failures if none succeed.
public protocol PIAAccountAPI: Sendable {
    // MARK: - Token Access

    /// Returns the cached API token, if available.
    ///
    /// This property provides access to the API token that was obtained
    /// during login. The token is retrieved from secure storage.
    ///
    /// - Returns: The API token string, or `nil` if not logged in
    var apiToken: String? { get async }

    /// Returns the cached VPN token in "vpn_token_{username}:{password}" format, if available.
    ///
    /// This property provides access to the VPN authentication token.
    /// The format is required for VPN server authentication.
    ///
    /// - Returns: The formatted VPN token string, or `nil` if not logged in
    var vpnToken: String? { get async }

    /// Returns the cached API token synchronously, reading it from the Keychain when nothing is cached yet.
    ///
    /// DEPRECATED: Use `apiToken` async property instead. This method exists
    /// for backwards compatibility and will be removed in a future version.
    ///
    /// - Returns: The API token string, or `nil` if not logged in
    @available(*, deprecated, message: "Use async apiToken property instead")
    var syncApiToken: String? { get }

    /// Returns the cached VPN token synchronously, reading it from the Keychain when nothing is cached yet.
    ///
    /// DEPRECATED: Use `vpnToken` async property instead. This method exists
    /// for backwards compatibility and will be removed in a future version.
    ///
    /// - Returns: The formatted VPN token string, or `nil` if not logged in
    @available(*, deprecated, message: "Use async vpnToken property instead")
    var syncVpnToken: String? { get }

    // MARK: - Authentication

    /// Authenticates with username and password credentials.
    ///
    /// On success, API and VPN tokens are obtained and stored securely in the Keychain.
    /// The tokens can be accessed via the `apiToken` and `vpnToken` properties.
    ///
    /// - Parameters:
    ///   - username: The PIA account username
    ///   - password: The PIA account password
    /// - Throws: `PIAAccountError` with code 401 if credentials are invalid,
    ///           or network/server errors for other failures
    func loginWithCredentials(username: String, password: String) async throws

    /// Authenticates with a StoreKit 2 signed transaction (iOS-specific).
    ///
    /// Use this method to authenticate users who have purchased a subscription
    /// through the iOS App Store. The transaction is validated server-side.
    ///
    /// - Parameter receipt: The JWS representation of the StoreKit 2 transaction
    ///                      (`VerificationResult.jwsRepresentation`).
    /// - Throws: `PIAAccountError` with code 400 if the transaction is invalid,
    ///           401 if subscription is not active, or network/server errors
    func loginWithReceipt(receipt: JWS) async throws

    /// Sends a login link via email.
    ///
    /// Sends a magic login link to the specified email address. The user can
    /// click the link to authenticate without entering credentials.
    ///
    /// - Parameter email: Email address to send the login link to
    /// - Throws: `PIAAccountError` with code 404 if email not found,
    ///           or network/server errors
    func loginLink(email: String) async throws

    /// Migrates an existing API token from a previous session or device.
    ///
    /// Use this to restore authentication when you have a valid API token
    /// from a previous session. The token will be validated and a new VPN token obtained.
    ///
    /// - Parameter apiToken: The API token to migrate
    /// - Throws: `PIAAccountError` with code 401 if token is invalid or expired
    func migrateApiToken(apiToken: String) async throws

    /// Logs out and clears all stored tokens.
    ///
    /// Sends a logout request to the server (best effort) and clears tokens from
    /// the Keychain. Even if the server request fails, local tokens are cleared.
    ///
    /// After logout, `apiToken` and `vpnToken` will return `nil`.
    ///
    /// - Throws: Typically does not throw - errors are swallowed since cleanup
    ///           always proceeds regardless of server response
    func logout() async throws

    /// Clears the stored tokens without contacting the server.
    ///
    /// Use it when local data must go, such as on a fresh install that finds tokens left in the Keychain.
    func clearTokens() async

    /// Generates a QR login token for a signed-out device (tvOS) to show as a QR code.
    ///
    /// The request is not authenticated, and nothing is persisted.
    ///
    /// - Returns: The login token and its ISO 8601 expiry date
    /// - Throws: `PIAAccountError` on network or server errors
    func generateLoginQR() async throws -> LoginQRTokenInformation

    /// Validates a QR login token and returns an API token.
    ///
    /// This method validates a QR code token obtained from a desktop login flow.
    /// Unlike other login methods, this does NOT persist tokens or fetch VPN tokens -
    /// it only validates the QR token and returns the API token to the caller.
    ///
    /// - Parameter qrToken: The QR token to validate
    /// - Returns: The API token string if validation succeeds
    /// - Throws: `PIAAccountError` with code 401 if token is invalid,
    ///           or network/server errors
    func validateLoginQR(qrToken: String) async throws -> String

    /// Binds a QR login token shown on another device (tvOS) to the current account,
    /// signing that device in.
    ///
    /// - Parameter qrToken: The QR token scanned from the other device
    /// - Throws: `PIAAccountError` if the user is not logged in or the request fails
    func bindLoginQR(qrToken: String) async throws

    // MARK: - Account Management

    /// Retrieves current account details
    /// - Returns: Account information
    /// - Throws: PIAAccountError if the request fails
    func accountDetails() async throws -> AccountInformation

    /// Deletes the current account
    /// - Throws: PIAAccountError if deletion fails
    func deleteAccount() async throws

    /// Retrieves the geolocation of the caller's public IP
    /// - Parameter requestTimeoutMillis: Timeout in milliseconds
    /// - Returns: Geo information
    /// - Throws: PIAAccountError if the request fails
    func geo(requestTimeoutMillis: UInt) async throws -> GeoInformation

    // MARK: - Email Management

    /// Sets or updates the account email
    /// - Parameters:
    ///   - email: New email address
    ///   - resetPassword: Whether to trigger password reset
    /// - Returns: New password if resetPassword is true, nil otherwise
    /// - Throws: PIAAccountError if the request fails
    @discardableResult
    func setEmail(email: String, resetPassword: Bool) async throws -> String?

    // MARK: - Dedicated IP

    /// Retrieves the list of countries and regions where Dedicated IPs are available.
    ///
    /// This is the first step in the DIP acquisition flow. Call this to discover
    /// which countries and specific regions support Dedicated IP allocation.
    ///
    /// - Returns: Response containing available countries and their regions
    /// - Throws: `PIAAccountError` with code 401 if not authenticated,
    ///           or network/server errors
    func supportedDedicatedIPCountries() async throws -> DipCountriesResponse

    /// Acquires a Dedicated IP token for a specific country and region.
    ///
    /// This is the second step in the DIP acquisition flow. After discovering
    /// available regions with `supportedDedicatedIPCountries()`, call this method
    /// to acquire a DIP token for your chosen location.
    ///
    /// The returned token should be stored and later redeemed using `redeemDedicatedIPs(dipTokens:)`
    /// to activate and retrieve the actual IP address.
    ///
    /// - Parameters:
    ///   - countryCode: ISO country code (e.g., "US", "GB") from `supportedDedicatedIPCountries()`
    ///   - regionName: Region name (e.g., "New York", "London") from `supportedDedicatedIPCountries()`
    /// - Returns: Token details including the DIP token string
    /// - Throws: `PIAAccountError` with code 401 if not authenticated,
    ///           400 if the region is unavailable or invalid, or network/server errors
    func getDedicatedIP(countryCode: String, regionName: String) async throws -> DedicatedIPTokenDetails

    /// Redeems Dedicated IP tokens to activate them.
    ///
    /// This is the third step in the DIP acquisition flow. After acquiring tokens
    /// with `getDedicatedIP(countryCode:regionName:)`, call this method to redeem
    /// and activate the Dedicated IPs.
    ///
    /// - Parameter dipTokens: Array of DIP tokens to redeem
    /// - Returns: Array of dedicated IP information
    /// - Throws: PIAAccountError if the request fails
    func redeemDedicatedIPs(dipTokens: [String]) async throws -> [DedicatedIPInformation]

    /// Renews a dedicated IP
    /// - Parameter ipToken: The IP token to renew
    /// - Throws: PIAAccountError if renewal fails
    func renewDedicatedIP(ipToken: String) async throws

    // MARK: - Subscriptions (iOS)

    /// Retrieves iOS subscription information
    /// - Parameter receipt: Optional JWS StoreKit 2 transaction
    /// - Returns: Subscription information
    /// - Throws: PIAAccountError if the request fails
    func subscriptions(receipt: JWS?) async throws -> IOSSubscriptionInformation

    // MARK: - Payment (iOS)

    /// Updates payment information
    /// - Parameters:
    ///   - username: Account username
    ///   - password: Account password
    ///   - information: Payment information
    /// - Throws: PIAAccountError if the update fails
    func payment(username: String, password: String, information: IOSPaymentInformation) async throws

    // MARK: - Sign Up

    /// Creates a new account
    /// - Parameter information: Sign up information
    /// - Returns: New account credentials
    /// - Throws: PIAAccountError if sign up fails
    func signUp(information: IOSSignupInformation) async throws -> VpnSignUpInformation

    // MARK: - Apple Promotional Offers (iOS)

    /// Checks which Apple promotional offers the subscriber may redeem.
    ///
    /// Unauthenticated (the signed transaction is the proof of subscription). A `PIAAccountError`
    /// with `code == 404` means the feature is disabled server-side (kill switch) — treat as
    /// "no offers available".
    /// - Parameters:
    ///   - receipt: StoreKit 2 signed transaction JWS (current or expired subscription).
    ///   - country: Optional ISO 3166-1 alpha-2 device country.
    /// - Returns: The eligible offer identifiers (empty = not eligible).
    /// - Throws: PIAAccountError if the request fails.
    func promoOffersEligibility(receipt: JWS, country: String?) async throws -> PromoOffersEligibilityResponse

    /// Requests the one-time signature the App Store requires to apply a promotional offer.
    ///
    /// Unauthenticated. A `PIAAccountError` with `code == 403` means the user is not eligible for
    /// this offer — re-run eligibility rather than retrying with the same input.
    /// - Parameters:
    ///   - receipt: StoreKit 2 signed transaction JWS.
    ///   - productIdentifier: App Store product id of the subscription being purchased.
    ///   - offerIdentifier: One of the identifiers returned by `promoOffersEligibility`.
    ///   - appAccountToken: UUID that must match the value set on the purchase.
    ///   - country: Optional ISO 3166-1 alpha-2 device country.
    /// - Returns: The signature payload to attach to the purchase.
    /// - Throws: PIAAccountError if signing fails.
    func promoOffersSign(
        receipt: JWS,
        productIdentifier: String,
        offerIdentifier: String,
        appAccountToken: UUID,
        country: String?
    ) async throws -> PromoOffersSignResponse

    // MARK: - Social

    /// Sends an invite to an email address
    /// - Parameters:
    ///   - email: Recipient email address
    ///   - name: Recipient name
    /// - Throws: PIAAccountError if the request fails
    func sendInvite(email: String, name: String) async throws

    /// Retrieves invitation/referral details
    /// - Returns: Invites details information
    /// - Throws: PIAAccountError if the request fails
    func invitesDetails() async throws -> InvitesDetailsInformation

    // MARK: - Promotions

    /// Redeems a gift card or promo code
    /// - Parameters:
    ///   - email: Email address for redemption
    ///   - code: Gift card or promo code
    /// - Returns: Redemption information
    /// - Throws: PIAAccountError if redemption fails
    func redeem(email: String, code: String) async throws -> RedeemInformation

    // MARK: - Feature Management

    /// Retrieves in-app messages
    /// - Parameter appVersion: Application version string
    /// - Returns: Message information
    /// - Throws: PIAAccountError if the request fails
    func message(appVersion: String) async throws -> MessageInformation

    /// Retrieves feature flags
    /// - Returns: Feature flags information
    /// - Throws: PIAAccountError if the request fails
    func featureFlags() async throws -> FeatureFlagsInformation
}
