//
//  Task+Timeout.swift
//  PIA Common
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation

extension Task where Failure == Never, Success: Sendable {
    /// The task's value, or `nil` when it has not finished within `timeout`.
    ///
    /// Unlike a race that cancels the loser, the task keeps running after the timeout, so a late
    /// answer can still be read later.
    func value(within timeout: TimeInterval) async -> Success? {
        let answers = AsyncStream<Success?> { continuation in
            let timer = Task<Void, Never> {
                try? await Task<Never, Never>.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                continuation.yield(nil)
                continuation.finish()
            }
            // Cancelling this waiter does not cancel the task it waits on.
            let waiter = Task<Void, Never> {
                continuation.yield(await self.value)
                continuation.finish()
            }
            continuation.onTermination = { _ in
                timer.cancel()
                waiter.cancel()
            }
        }

        for await answer in answers {
            return answer
        }

        return nil
    }
}
