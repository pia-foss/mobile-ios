import Foundation

/// API endpoint paths
enum APIPath: String, Sendable {
    case login = "/api/client/v5/api_token"
    case vpnToken = "/api/client/v5/vpn_token"
    case refreshAPIToken = "/api/client/v5/refresh"
    case signup = "/api/client/v5/signup"
    case setEmail = "/api/client/account"
    case loginLink = "/api/client/v2/login_link"
    case logout = "/api/client/v2/expire_token"
    case accountDetails = "/api/client/v2/account"
    case deleteAccount = "/api/client/v5/account"
    case geo = "/api/geo"
    case invites = "/api/client/invites"
    case redeem = "/api/client/giftcard_redeem"
    case refreshToken = "/api/client/v4/refresh"
    case messages = "/api/client/v2/messages"
    case dedicatedIP = "/api/client/v2/dedicated_ip"
    case renewDedicatedIP = "/api/client/v2/check_renew_dip"
    case iosPayment = "/api/client/payment"
    case iosSubscriptions = "/api/client/ios"
    case iosFeatureFlag = "/clients/desktop/ios-flags"
    case generateLoginToken = "/api/client/v5/login_token"
    case validateQR = "/api/client/v5/login_token/auth"
    case bindLoginToken = "/api/client/v5/login_token/bind"
    case supportedDedicatedIPCountries = "/api/client/v5/dip_regions"
    case getDedicatedIP = "/api/client/v5/redeem_dip_token"
    case promoOffersEligibility = "/api/client/v5/promo_offers/eligibility"
    case promoOffersSign = "/api/client/v5/promo_offers/sign"

    /// Returns the subdomain for this API path
    var subdomain: String {
        switch self {
        case .login, .vpnToken, .refreshAPIToken, .generateLoginToken, .validateQR, .bindLoginToken, .supportedDedicatedIPCountries, .getDedicatedIP, .signup,
            .promoOffersEligibility, .promoOffersSign:
            return "apiv5"
        case .loginLink, .logout, .accountDetails, .messages, .dedicatedIP, .renewDedicatedIP:
            return "apiv2"
        case .deleteAccount:
            return "apiv5"
        case .refreshToken:
            return "apiv4"
        case .setEmail, .geo, .invites, .redeem, .iosPayment, .iosSubscriptions, .iosFeatureFlag:
            return "api"
        }
    }
}
