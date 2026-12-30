//
//  VPNProvider+TunnelLog.swift
//  PIALibrary
//
//  Created by Diego Trevisan on 07.08.26.
//  Copyright © 2026 Private Internet Access, Inc.
//
//  This file is part of the Private Internet Access iOS Client.
//
//  The Private Internet Access iOS Client is free software: you can redistribute it and/or
//  modify it under the terms of the GNU General Public License as published by the Free
//  Software Foundation, either version 3 of the License, or (at your option) any later version.
//
//  The Private Internet Access iOS Client is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
//  or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more
//  details.
//
//  You should have received a copy of the GNU General Public License along with the Private
//  Internet Access iOS Client.  If not, see <https://www.gnu.org/licenses/>.
//

import Foundation

extension VPNProvider {

    // Resolves to nil on error or timeout. The tunnel never replies to the provider message when
    // its process is wedged (e.g. after a network change), so an unguarded bridge would suspend
    // forever; the caller treats a missing log as a non-fatal, reportable condition.
    public func tunnelLog(timeout: TimeInterval = 5) async -> String? {
        await firstResult(within: timeout, orElse: nil) {
            try? await self.requestTunnelLog()
        }
    }
}

/// Returns `operation`'s result, or `fallback` once `timeout` seconds pass first.
///
/// Whichever arrives first wins. An unresponsive Network Extension may never answer, so the
/// operation runs in an unstructured task that is left behind rather than awaited: a task group
/// would wait on it forever. `AsyncStream` makes the race safe, since yielding to a finished
/// stream is a no-op.
func firstResult<T>(
    within timeout: TimeInterval,
    orElse fallback: T,
    _ operation: @escaping @MainActor () async -> T
) async -> T {
    let results = AsyncStream<T> { continuation in
        let timeoutTask = Task {
            try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
            continuation.yield(fallback)
            continuation.finish()
        }
        let operationTask = Task { @MainActor in
            continuation.yield(await operation())
            continuation.finish()
        }
        continuation.onTermination = { _ in
            timeoutTask.cancel()
            operationTask.cancel()
        }
    }
    for await result in results {
        return result
    }
    return fallback
}
