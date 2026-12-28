import Foundation
import Testing

@testable import PIAVPN

@Suite("Waiting for the shared state to become readable (first unlock after a reboot)")
struct PIAEndpointRepositoryUnlockWaitTests {

    /// Answers "unreadable" for the first `lockedChecks` checks, readable after, and counts them.
    private final class Lock: @unchecked Sendable {
        private let lock = NSLock()
        private var remaining: Int
        private var count = 0

        init(lockedChecks: Int) {
            self.remaining = lockedChecks
        }

        var checks: Int {
            lock.lock()
            defer { lock.unlock() }
            return count
        }

        func isUnreadable() -> Bool {
            lock.lock()
            defer { lock.unlock() }
            count += 1
            guard remaining > 0 else { return false }
            remaining -= 1
            return true
        }
    }

    private static func repository(_ lock: Lock) -> PIAEndpointRepository {
        PIAEndpointRepository(
            isSharedStateUnreadable: { lock.isUnreadable() },
            unreadablePollInterval: 1_000_000  // 1 ms
        )
    }

    /// Yields until `lock` has been checked at least `count` times.
    private static func waitForChecks(_ count: Int, on lock: Lock) async {
        while lock.checks < count {
            await Task.yield()
        }
    }

    #if os(iOS) && !targetEnvironment(macCatalyst)
        @Test("readable shared state is checked once and not waited on")
        func readablePassesStraightThrough() async throws {
            let lock = Lock(lockedChecks: 0)

            try await Self.repository(lock).waitUntilSharedStateReadable()

            #expect(lock.checks == 1)
        }

        @Test("the wait lasts while the shared state is unreadable and ends once it reads")
        func waitsUntilReadable() async throws {
            let lock = Lock(lockedChecks: 3)

            try await Self.repository(lock).waitUntilSharedStateReadable()

            // Three checks answer "unreadable", the fourth reads.
            #expect(lock.checks == 4)
        }

        @Test("nextConfiguration builds nothing while the shared state is unreadable")
        func nextConfigurationHoldsWhileUnreadable() async throws {
            let lock = Lock(lockedChecks: .max)
            let repository = Self.repository(lock)
            let pull = Task { try await repository.nextConfiguration() }

            // Still polling after several checks: held, not returned with a batch from defaults.
            await Self.waitForChecks(5, on: lock)
            #expect(await repository.latestBatch.current().isEmpty)

            pull.cancel()
            await #expect(throws: CancellationError.self) {
                _ = try await pull.value
            }
        }

        @Test("stopping the tunnel ends the wait with CancellationError")
        func cancellationEndsTheWait() async throws {
            let lock = Lock(lockedChecks: .max)
            let repository = Self.repository(lock)
            let wait = Task { try await repository.waitUntilSharedStateReadable() }

            await Self.waitForChecks(2, on: lock)
            wait.cancel()

            await #expect(throws: CancellationError.self) {
                try await wait.value
            }
        }
    #else
        @Test("off iOS the shared state is never checked, so nothing is ever held")
        func neverWaitsOffIOS() async throws {
            let lock = Lock(lockedChecks: .max)

            try await Self.repository(lock).waitUntilSharedStateReadable()

            #expect(lock.checks == 0)
        }
    #endif
}
