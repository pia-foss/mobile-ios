import AppIntents
import PIALibrary
import PIALocalizations

@available(iOS 16.0, *)
private let log = PIALogger.logger(for: PIAVPNToggleIntent.self)

@available(iOS 16.0, *)
struct PIAVPNToggleIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle VPN Connection"
    static var isDiscoverable: Bool = false
    static var openAppWhenRun: Bool = true

    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground }

    func perform() async throws -> some IntentResult {
        // Waits a little, allowing the app to fully open from a cold start if needed.
        try? await Task.sleep(nanoseconds: 200 * 1_000_000)
        do {
            try await Self.toggle()
        } catch {
            log.error("Failed to toggle VPN: \(error)")
        }
        return .result()
    }

    @MainActor
    private static func toggle() async throws {
        if Client.providers.vpnProvider.isVPNConnected {
            try await Client.providers.vpnProvider.disconnect()
        } else {
            try await Client.providers.vpnProvider.connect()
        }
    }
}
