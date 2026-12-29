import Foundation

@testable import PIALibrary

/// An in-memory secure store for the account credentials and the Dedicated IP tokens, since the
/// keychain isn't available to these tests.
final class StubSecureStore: SecureStore, @unchecked Sendable {
    private var storedDIPTokens: [String]
    private var storedUsername: String?
    private var storedPublicUsername: String?
    private var storedPasswords: [String: String] = [:]

    init(dipTokens: [String] = []) {
        storedDIPTokens = dipTokens
    }

    func dipTokens() -> [String]? { storedDIPTokens }
    func setDIPToken(_ dipToken: String) {
        if !storedDIPTokens.contains(dipToken) { storedDIPTokens.append(dipToken) }
    }
    func remove(_ dipToken: String) { storedDIPTokens.removeAll { $0 == dipToken } }
    func removeDIPTokens() { storedDIPTokens = [] }

    func username() -> String? { storedUsername }
    func setUsername(_ username: String?) { storedUsername = username }
    func publicUsername() -> String? { storedPublicUsername }
    func setPublicUsername(_ username: String?) { storedPublicUsername = username }
    func password(for username: String) -> String? { storedPasswords[username] }
    func setPassword(_ password: String?, for username: String) { storedPasswords[username] = password }
    func passwordReference(for username: String) -> Data? { nil }
    func token(for username: String) -> String? { nil }
    func setTokenData(_ tokenData: Data, for tokenKey: String) {}
    func clearToken(for username: String) {}
    func tokenKey(for username: String) -> String { username }
    func setPassword(_ password: String?, forDipToken dip: String) {}
    func passwordReference(forDipToken dip: String) -> Data? { nil }
    func clear(for username: String) { storedPasswords[username] = nil }
}
