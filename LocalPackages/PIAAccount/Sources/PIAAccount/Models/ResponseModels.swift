import Foundation

// MARK: - Account Information

/// Account status and subscription details.
///
/// Contains comprehensive information about a PIA account including subscription status,
/// expiration details, and account capabilities.
public struct AccountInformation: Codable, Sendable {
    /// Whether the account is currently active and can use VPN services
    public let active: Bool

    /// Whether the account can send referral invites
    public let canInvite: Bool

    /// Whether the subscription has been canceled (but may still be active until expiration)
    public let canceled: Bool

    /// Number of days remaining until subscription expires
    public let daysRemaining: Int

    /// Email address associated with the account
    public let email: String

    /// Unix timestamp when the subscription expires
    public let expirationTime: Int

    /// Whether to show expiration alert to the user
    public let expireAlert: Bool

    /// Whether the subscription has already expired
    public let expired: Bool

    /// Whether payment is required to reactivate the account
    public let needsPayment: Bool

    /// Subscription plan name (e.g., "yearly", "monthly")
    public let plan: String

    /// App Store product identifier (iOS only), if applicable
    public let productId: String?

    /// Whether the subscription automatically renews
    public let recurring: Bool

    /// URL to renew the subscription
    public let renewUrl: String

    /// Whether the subscription can be renewed
    public let renewable: Bool

    /// PIA account username
    public let username: String

    public init(
        active: Bool,
        canInvite: Bool,
        canceled: Bool,
        daysRemaining: Int,
        email: String,
        expirationTime: Int,
        expireAlert: Bool,
        expired: Bool,
        needsPayment: Bool,
        plan: String,
        productId: String?,
        recurring: Bool,
        renewUrl: String,
        renewable: Bool,
        username: String
    ) {
        self.active = active
        self.canInvite = canInvite
        self.canceled = canceled
        self.daysRemaining = daysRemaining
        self.email = email
        self.expirationTime = expirationTime
        self.expireAlert = expireAlert
        self.expired = expired
        self.needsPayment = needsPayment
        self.plan = plan
        self.productId = productId
        self.recurring = recurring
        self.renewUrl = renewUrl
        self.renewable = renewable
        self.username = username
    }

    enum CodingKeys: String, CodingKey {
        case active, canceled, email, expired, plan, recurring, renewable, username
        case canInvite = "can_invite"
        case daysRemaining = "days_remaining"
        case expirationTime = "expiration_time"
        case expireAlert = "expire_alert"
        case needsPayment = "needs_payment"
        case productId = "product_id"
        case renewUrl = "renew_url"
    }
}

// MARK: - iOS Subscription Information

/// iOS subscription information including available products
public struct IOSSubscriptionInformation: Codable, Sendable {
    public let availableProducts: [AvailableProduct]
    public let eligibleForTrial: Bool
    public let receipt: Receipt
    public let status: String

    enum CodingKeys: String, CodingKey {
        case receipt, status
        case availableProducts = "available_products"
        case eligibleForTrial = "eligible_for_trial"
    }

    public struct AvailableProduct: Codable, Sendable {
        public let id: String
        public let legacy: Bool
        public let plan: String
        public let price: String
    }

    public struct Receipt: Codable, Sendable {
        public let eligibleForTrial: Bool

        enum CodingKeys: String, CodingKey {
            case eligibleForTrial = "eligible_for_trial"
        }
    }
}

// MARK: - Dedicated IP Information

/// Dedicated IP status and details
public struct DedicatedIPInformation: Codable, Sendable {
    public let id: String?
    public let ip: String?
    public let cn: String?
    public let groups: [String]?
    public let dipExpire: Int?
    public let dipToken: String
    public let status: Status

    public enum Status: String, Codable, Sendable {
        case active
        case expired
        case invalid
        case error
    }

    enum CodingKeys: String, CodingKey {
        case id, ip, cn, groups
        case dipExpire = "dip_expire"
        case dipToken = "dip_token"
        case status
    }
}

// MARK: - Geo Information

/// Geolocation of the caller's public IP. Only the fields the client acts on are decoded.
public struct GeoInformation: Codable, Sendable {
    public let ip: String
    public let countryCode: String?
    public let usingPIAServer: Bool?

    private enum CodingKeys: String, CodingKey {
        case ip
        case countryCode = "country_code2"
        case usingPIAServer = "using_pia_server"
    }
}

// MARK: - Feature Flags Information

/// Feature flags for the application
public struct FeatureFlagsInformation: Codable, Sendable {
    public let flags: [String]
}

// MARK: - Message Information

/// In-app message information
public struct MessageInformation: Codable, Sendable {
    public let message: Message?

    public struct Message: Codable, Sendable {
        public let id: String
        public let text: [String: String]
        public let link: [String: String]
        public let view: String
        public let action: String?
    }
}

// MARK: - Invites Details Information

/// Referral/invite program details
public struct InvitesDetailsInformation: Codable, Sendable {
    public let invites: Invites

    public struct Invites: Codable, Sendable {
        public let total: Int
        public let rewarded: Int
    }
}

// MARK: - API

/// Namespace for API response models, to tell them apart from the app's models of the same name.
public enum API {}

// MARK: - Login QR Token

extension API {
    /// A QR login token for a signed-out device to show as a QR code
    public struct LoginQRToken: Codable, Sendable {
        public let loginToken: String
        /// ISO 8601 expiration date string
        public let expiresAt: String

        enum CodingKeys: String, CodingKey {
            case loginToken = "login_token"
            case expiresAt = "expires_at"
        }
    }
}

// MARK: - Redeem Information

/// Gift card/promo code redemption result
public struct RedeemInformation: Codable, Sendable {
    public let username: String?
    public let message: String?
}

// MARK: - Sign Up Information

/// New account credentials after sign up
public struct SignUpInformation: Codable, Sendable {
    public let username: String
    public let password: String
}

// MARK: - Set Email Information

/// Response from setEmail endpoint when password reset is requested
public struct SetEmailInformation: Codable, Sendable {
    public let password: String?

    enum CodingKeys: String, CodingKey {
        case password
    }
}

// MARK: - Dedicated IP Discovery

/// Response containing available Dedicated IP countries and regions
public struct DipCountriesResponse: Codable, Sendable {
    /// List of countries where Dedicated IPs are available
    public let dedicatedIpCountriesAvailable: [DedicatedIpCountry]
}

/// Information about a country offering Dedicated IPs
public struct DedicatedIpCountry: Codable, Sendable {
    /// ISO country code (e.g., "US", "GB")
    public let countryCode: String

    /// Display name of the country
    public let name: String

    /// List of newly available region names
    public let newRegions: [String]

    /// List of all available region names
    public let regions: [String]

    enum CodingKeys: String, CodingKey {
        case countryCode = "country_code"
        case name
        case newRegions = "new_regions"
        case regions
    }
}

/// Response containing details of a newly acquired Dedicated IP token
public struct DedicatedIPTokenDetails: Codable, Sendable {
    /// Metadata about the DIP location and configuration
    public let metaData: [MetaData]

    /// Partner identifier for the DIP
    public let partnersId: Int

    /// ISO 8601 timestamp when the token was redeemed
    public let redeemedAt: String

    /// The DIP token string (used later in redemption)
    public let token: String

    enum CodingKeys: String, CodingKey {
        case metaData = "meta_data"
        case partnersId = "partners_id"
        case redeemedAt = "redeemed_at"
        case token
    }

    /// Metadata about the DIP configuration
    public struct MetaData: Codable, Sendable {
        /// Common name (server identifier)
        public let commonName: String

        /// Region identifier
        public let regionId: String

        enum CodingKeys: String, CodingKey {
            case commonName = "common_name"
            case regionId = "region_id"
        }
    }
}

/// New account credentials after VPN sign up. Can be either:
/// - username + password
/// - username + apiToken + expiresAt
public struct VpnSignUpInformation: Codable, Sendable {
    /// The newly created user's username
    public let username: String
    /// The newly created user's password. Might be missing due to some error on account creation.
    public let password: String?
    /// The API token string
    public let apiToken: String
    /// ISO 8601 expiration date string
    public let expiresAt: String

    enum CodingKeys: String, CodingKey {
        case username = "username"
        case password = "password"
        case apiToken = "api_token"
        case expiresAt = "expires_at"
    }
}
