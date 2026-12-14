import Foundation
import PIABase
import Testing

@testable import PIAAccount

@Suite struct AccountAPIModelTests {

    private let receipt = JWS("receipt-jws")!

    // MARK: - Request Encoding Tests

    @Test("LoginRestorePurchasePayload encodes store, receipt and receipt version")
    func loginRestorePurchasePayloadEncoding() throws {
        let json = try encodeToDictionary(LoginRestorePurchasePayload(receipt: receipt))
        #expect(json["store"] as? String == "apple_app_store")
        #expect(json["receipt"] as? String == "receipt-jws")
        #expect(json["receipt_version"] as? Int == 2)
        #expect(json.count == 3)
    }

    @Test("IOSSignupInformation encodes all fields")
    func signupInformationEncoding() throws {
        let information = IOSSignupInformation(receipt: receipt, email: "user@example.com", marketing: "marketing", debug: "debug")
        let json = try encodeToDictionary(information)
        #expect(json["store"] as? String == "apple_app_store")
        #expect(json["receipt"] as? String == "receipt-jws")
        #expect(json["receipt_version"] as? Int == 2)
        #expect(json["email"] as? String == "user@example.com")
        #expect(json["marketing"] as? String == "marketing")
        #expect(json["debug"] as? String == "debug")
    }

    @Test("IOSSignupInformation omits nil marketing and debug")
    func signupInformationEncodingWithoutOptionals() throws {
        let json = try encodeToDictionary(IOSSignupInformation(receipt: receipt, email: "user@example.com"))
        #expect(json["marketing"] == nil)
        #expect(json["debug"] == nil)
        #expect(json["email"] as? String == "user@example.com")
    }

    @Test("IOSPaymentInformation encodes the keys merged into the payment form")
    func paymentInformationEncoding() throws {
        let information = IOSPaymentInformation(receipt: receipt, marketing: "marketing", debug: "debug")
        let json = try encodeToDictionary(information)
        #expect(json["store"] as? String == "apple_app_store")
        #expect(json["receipt"] as? String == "receipt-jws")
        #expect(json["receipt_version"] as? Int == 2)
        #expect(json["marketing"] as? String == "marketing")
        #expect(json["debug"] as? String == "debug")
        #expect(json.count == 5)
    }

    // MARK: - Response Decoding Tests

    @Test("AccountInformation decodes from JSON")
    func accountInformationDecoding() throws {
        let json = """
            {"active": true, "can_invite": false, "canceled": true, "days_remaining": 12,
             "email": "user@example.com", "expiration_time": 1767225600, "expire_alert": true,
             "expired": false, "needs_payment": false, "plan": "yearly",
             "product_id": "com.privateinternetaccess.subscription.1year", "recurring": true,
             "renew_url": "https://example.com/renew", "renewable": true, "username": "p1234567"}
            """
        let info = try decode(AccountInformation.self, from: json)
        #expect(info.active)
        #expect(!info.canInvite)
        #expect(info.canceled)
        #expect(info.daysRemaining == 12)
        #expect(info.email == "user@example.com")
        #expect(info.expirationTime == 1_767_225_600)
        #expect(info.expireAlert)
        #expect(!info.expired)
        #expect(!info.needsPayment)
        #expect(info.plan == "yearly")
        #expect(info.productId == "com.privateinternetaccess.subscription.1year")
        #expect(info.recurring)
        #expect(info.renewUrl == "https://example.com/renew")
        #expect(info.renewable)
        #expect(info.username == "p1234567")
    }

    @Test("AccountInformation decodes without a product id")
    func accountInformationDecodingWithoutProductId() throws {
        let json = """
            {"active": true, "can_invite": true, "canceled": false, "days_remaining": 30,
             "email": "user@example.com", "expiration_time": 1767225600, "expire_alert": false,
             "expired": false, "needs_payment": false, "plan": "monthly", "recurring": true,
             "renew_url": "https://example.com/renew", "renewable": true, "username": "p1234567"}
            """
        let info = try decode(AccountInformation.self, from: json)
        #expect(info.productId == nil)
    }

    @Test("AccountInformation fails to decode when required fields are missing")
    func accountInformationDecodingFailsWithMissingFields() {
        #expect(throws: DecodingError.self) {
            try decode(AccountInformation.self, from: #"{"active": true}"#)
        }
    }

    @Test("FeatureFlagsInformation decodes from JSON")
    func featureFlagsDecoding() throws {
        let info = try decode(FeatureFlagsInformation.self, from: #"{"flags": ["flag_one", "flag_two"]}"#)
        #expect(info.flags == ["flag_one", "flag_two"])
    }

    @Test("FeatureFlagsInformation fails to decode invalid JSON")
    func featureFlagsDecodingFailsWithInvalidData() {
        #expect(throws: DecodingError.self) {
            try decode(FeatureFlagsInformation.self, from: #"{"flags": "not-an-array"}"#)
        }
    }

    @Test("IOSSubscriptionInformation decodes from JSON")
    func subscriptionInformationDecoding() throws {
        let json = """
            {"available_products": [
                {"id": "com.privateinternetaccess.subscription.1month", "legacy": false, "plan": "monthly", "price": "11.99"},
                {"id": "com.privateinternetaccess.subscription.1year", "legacy": false, "plan": "yearly", "price": "71.99"}
             ],
             "eligible_for_trial": true, "receipt": {"eligible_for_trial": false}, "status": "active"}
            """
        let info = try decode(IOSSubscriptionInformation.self, from: json)
        #expect(info.availableProducts.count == 2)
        #expect(info.availableProducts[0].id == "com.privateinternetaccess.subscription.1month")
        #expect(info.availableProducts[0].plan == "monthly")
        #expect(info.availableProducts[0].price == "11.99")
        #expect(!info.availableProducts[0].legacy)
        #expect(info.eligibleForTrial)
        #expect(!info.receipt.eligibleForTrial)
        #expect(info.status == "active")
    }

    @Test("SetEmailInformation decodes the temporary password")
    func setEmailInformationDecoding() throws {
        let info = try decode(SetEmailInformation.self, from: #"{"password": "temp-password"}"#)
        #expect(info.password == "temp-password")
    }

    @Test("SetEmailInformation decodes a missing password as nil")
    func setEmailInformationDecodingWithoutPassword() throws {
        let info = try decode(SetEmailInformation.self, from: "{}")
        #expect(info.password == nil)
    }

    // MARK: - Helpers

    private func encodeToDictionary(_ value: some Encodable) throws -> [String: Any] {
        let data = try JSONEncoder.piaCodable.encode(value)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func decode<T: Decodable>(_ type: T.Type, from json: String) throws -> T {
        try JSONDecoder.piaCodable.decode(type, from: Data(json.utf8))
    }
}
