import Foundation
import Testing

@testable import PIAAccount

@Suite struct LoginQRAPITests {

    @Test("Login QR token information decodes login_token and expires_at")
    func loginQRTokenInformationDecoding() throws {
        let data = Data(
            """
            {"login_token":"f1ecc01aff18fe7","expires_at":"2024-03-15T16:43:24Z"}
            """.utf8)
        let information = try JSONDecoder.piaCodable.decode(LoginQRTokenInformation.self, from: data)
        #expect(information.loginToken == "f1ecc01aff18fe7")
        #expect(information.expiresAt == "2024-03-15T16:43:24Z")
    }

    @Test("Generate login token endpoint has the correct path and subdomain")
    func generateLoginTokenPath() {
        #expect(APIPath.generateLoginToken.rawValue == "/api/client/v5/login_token")
        #expect(APIPath.generateLoginToken.subdomain == "apiv5")
    }

    @Test("BindLoginTokenRequest encodes the token as login_token")
    func bindLoginTokenRequestEncoding() throws {
        let request = BindLoginTokenRequest(loginToken: "qr-token")
        let data = try JSONEncoder.piaCodable.encode(request)
        let json = try JSONSerialization.jsonObject(with: data) as! [String: String]
        #expect(json == ["login_token": "qr-token"])
    }

    @Test("Bind login token endpoint has the correct path")
    func bindLoginTokenPath() {
        #expect(APIPath.bindLoginToken.rawValue == "/api/client/v5/login_token/bind")
    }

    @Test("Bind login token endpoint uses the apiv5 subdomain")
    func bindLoginTokenSubdomain() {
        #expect(APIPath.bindLoginToken.subdomain == "apiv5")
    }
}
