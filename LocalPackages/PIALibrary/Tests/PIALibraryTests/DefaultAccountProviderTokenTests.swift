import XCTest

@testable import PIALibrary

/// The account tokens come from PIAAccount, through `WebServices`.
final class DefaultAccountProviderTokenTests: XCTestCase {
    private var originalAccountProvider: AccountProvider!

    override func setUp() {
        super.setUp()
        originalAccountProvider = Client.providers.accountProvider
        Client.database = Client.Database(
            plain: UserDefaultsStore(group: "group.com.privateinternetaccess"),
            secure: StubSecureStore()
        )
    }

    override func tearDown() {
        Client.database.truncate()
        Client.providers.accountProvider = originalAccountProvider
        super.tearDown()
    }

    func testTokensComeFromTheWebServices() {
        let webServices = MockWebServices()
        webServices.apiToken = "api-token"
        webServices.vpnToken = "vpn_token_user:pass"
        let provider = DefaultAccountProvider(webServices: webServices)
        // The username and password are read back through `Client.providers`.
        Client.providers.accountProvider = provider

        XCTAssertEqual(provider.apiToken, "api-token")
        XCTAssertEqual(provider.vpnToken, "vpn_token_user:pass")
        XCTAssertEqual(provider.vpnTokenUsername, "vpn_token_user")
        XCTAssertEqual(provider.vpnTokenPassword, "pass")
    }

    @MainActor
    func testCleaningTheDatabaseClearsTheTokens() async {
        let webServices = MockWebServices()
        let provider = DefaultAccountProvider(webServices: webServices)

        await provider.cleanDatabase()

        XCTAssertEqual(webServices.clearTokensCount, 1)
    }

    @MainActor
    func testRefreshingTheAccountWhileLoggedOutThrowsUnauthorized() async {
        let webServices = MockWebServices()
        let provider = DefaultAccountProvider(webServices: webServices)

        do {
            _ = try await provider.refreshAccountInfo()
            XCTFail("Expected refreshAccountInfo to throw")
        } catch {
            XCTAssertEqual(error, .unauthorized)
        }
    }

    @MainActor
    func testTheMockAccountProviderUsesItsMockWebServices() async throws {
        let provider = MockAccountProvider()
        let webServices = try XCTUnwrap(provider.webServices as? MockWebServices)

        await provider.cleanDatabase()

        XCTAssertEqual(webServices.clearTokensCount, 1)
    }
}
