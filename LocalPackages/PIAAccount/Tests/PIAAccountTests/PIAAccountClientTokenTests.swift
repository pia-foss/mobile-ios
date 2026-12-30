import Foundation
import Testing

@testable import PIAAccount

/// The synchronous token accessors, which the app reads before anything has filled the token cache.
@Suite(.serialized) struct PIAAccountClientTokenTests {
    let tokenManager: TokenManager
    let client: PIAAccountClient

    init() {
        tokenManager = TokenManager(keychainService: "com.pia.test.\(UUID().uuidString)")
        client = PIAAccountClient(
            endpointProvider: TestEndpointProvider(),
            certificate: nil,
            userAgent: "Test/1.0",
            tokenManager: tokenManager
        )
    }

    @Test("The synchronous tokens are read from the Keychain when nothing is cached yet")
    func syncTokensFallBackToTheKeychain() async throws {
        await client.clearTokens()
        try await storeTokens()

        #expect(client.syncApiToken == "api-token")
        #expect(client.syncVpnToken == "vpn_token_user:pass")

        await client.clearTokens()
    }

    @Test("Clearing the tokens empties both the Keychain and the cache")
    func clearTokensEmptiesKeychainAndCache() async throws {
        try await storeTokens()
        // Fills the cache.
        _ = await client.apiToken
        _ = await client.vpnToken

        await client.clearTokens()

        #expect(client.syncApiToken == nil)
        #expect(client.syncVpnToken == nil)
        #expect(try tokenManager.getAPITokenString() == nil)
        #expect(try tokenManager.getVPNToken() == nil)
    }

    private func storeTokens() async throws {
        let futureDate = ISO8601DateFormatter().string(from: Date().addingTimeInterval(30 * 24 * 60 * 60))
        try await tokenManager.storeAPIToken(APITokenResponse(apiToken: "api-token", expiresAt: futureDate))
        try await tokenManager.storeVPNToken(
            VPNTokenResponse(vpnUsernameToken: "user", vpnPasswordToken: "pass", expiresAt: futureDate)
        )
    }

    private struct TestEndpointProvider: PIAAccountEndpointProvider {
        func accountEndpoints() -> [PIAAccountEndpoint] {
            [
                PIAAccountEndpoint(
                    ipOrRootDomain: "privateinternetaccess.com",
                    isProxy: false,
                    usePinnedCertificate: false,
                    certificateCommonName: nil
                )
            ]
        }
    }
}
