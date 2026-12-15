import Foundation
import Testing

@testable import PIAAccount

@Suite struct DedicatedIPAPITests {

    // MARK: - Model Decoding Tests

    @Test("DipCountriesResponse decodes from JSON")
    func dipCountriesDecoding() throws {
        let json = """
            {"dedicatedIpCountriesAvailable": [
                {"country_code": "US", "name": "United States",
                 "new_regions": ["NY"], "regions": ["NY", "LA"]}
            ]}
            """
        let data = json.data(using: .utf8)!
        let response = try JSONDecoder.piaCodable.decode(DipCountriesResponse.self, from: data)
        #expect(response.dedicatedIpCountriesAvailable.count == 1)
        #expect(response.dedicatedIpCountriesAvailable[0].countryCode == "US")
        #expect(response.dedicatedIpCountriesAvailable[0].name == "United States")
        #expect(response.dedicatedIpCountriesAvailable[0].newRegions == ["NY"])
        #expect(response.dedicatedIpCountriesAvailable[0].regions.count == 2)
    }

    @Test("DedicatedIPTokenDetails decodes from JSON")
    func tokenDetailsDecoding() throws {
        let json = """
            {"meta_data": [{"common_name": "us-ny-001", "region_id": "us_ny"}],
             "partners_id": 123, "redeemed_at": "2026-02-12T10:30:00Z", "token": "abc123"}
            """
        let data = json.data(using: .utf8)!
        let details = try JSONDecoder.piaCodable.decode(DedicatedIPTokenDetails.self, from: data)
        #expect(details.token == "abc123")
        #expect(details.partnersId == 123)
        #expect(details.redeemedAt == "2026-02-12T10:30:00Z")
        #expect(details.metaData.count == 1)
        #expect(details.metaData[0].commonName == "us-ny-001")
        #expect(details.metaData[0].regionId == "us_ny")
    }

    @Test("VpnSignUpInformation decodes from JSON")
    func vpnSignupDecoding() throws {
        let json = """
            {"username": "p1234567", "password": "abc123",
             "api_token": "token123", "expires_at": "2026-12-31T00:00:00Z"}
            """
        let data = json.data(using: .utf8)!
        let info = try JSONDecoder.piaCodable.decode(VpnSignUpInformation.self, from: data)
        #expect(info.username == "p1234567")
        #expect(info.password == "abc123")
        #expect(info.apiToken == "token123")
        #expect(info.expiresAt == "2026-12-31T00:00:00Z")
    }

    @Test("VpnSignUpInformation decodes without a password")
    func vpnSignupDecodingWithoutPassword() throws {
        let json = """
            {"username": "p1234567", "api_token": "token123", "expires_at": "2026-12-31T00:00:00Z"}
            """
        let info = try JSONDecoder.piaCodable.decode(VpnSignUpInformation.self, from: Data(json.utf8))
        #expect(info.password == nil)
    }

    @Test("GetDedicatedIPTokenRequest encodes to JSON correctly")
    func getDedicatedIPTokenRequestEncoding() throws {
        let request = GetDedicatedIPTokenRequest(countryCode: "GB", region: "London")
        let data = try JSONEncoder.piaCodable.encode(request)
        let json = try JSONSerialization.jsonObject(with: data) as! [String: String]
        #expect(json["country_code"] == "GB")
        #expect(json["region"] == "London")
    }

    @Test("Dedicated IP information decodes from a top-level array")
    func dedicatedIPInformationDecoding() throws {
        let json = """
            [
                {"id": "uk", "dip_token": "token1", "dip_expire": 13123,
                 "groups": ["ovpntcp", "ovpnudp", "wg"], "ip": "111.11.11.11", "cn": "cn", "status": "active"},
                {"id": null, "dip_token": "token2", "dip_expire": null,
                 "groups": null, "ip": null, "cn": null, "status": "expired"}
            ]
            """
        let infos = try JSONDecoder.piaCodable.decode([DedicatedIPInformation].self, from: Data(json.utf8))

        #expect(infos.count == 2)
        #expect(infos[0].id == "uk")
        #expect(infos[0].dipToken == "token1")
        #expect(infos[0].dipExpire == 13123)
        #expect(infos[0].groups == ["ovpntcp", "ovpnudp", "wg"])
        #expect(infos[0].ip == "111.11.11.11")
        #expect(infos[0].cn == "cn")
        #expect(infos[0].status == .active)
        #expect(infos[1].dipToken == "token2")
        #expect(infos[1].ip == nil)
        #expect(infos[1].status == .expired)
    }

    // MARK: - API Path Tests

    @Test("New DIP endpoints have correct paths")
    func dipEndpointPaths() {
        #expect(APIPath.supportedDedicatedIPCountries.rawValue == "/api/client/v5/dip_regions")
        #expect(APIPath.getDedicatedIP.rawValue == "/api/client/v5/redeem_dip_token")
    }

    @Test("New DIP endpoints use apiv5 subdomain")
    func dipEndpointSubdomains() {
        #expect(APIPath.supportedDedicatedIPCountries.subdomain == "apiv5")
        #expect(APIPath.getDedicatedIP.subdomain == "apiv5")
    }
}
