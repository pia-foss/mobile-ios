//
//  TeardownWait.swift
//  PIALibrary
//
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

/// Waits for a condition that only changes on a status notification, with a timeout.
///
/// Kept apart from `NEVPNConnection` so it can be tested without a real tunnel.
@MainActor
enum TeardownWait {

    /// Returns once `isDone` holds, checked now and after each element of `changes`, or once
    /// `timeout` seconds have passed, whichever comes first.
    static func wait(
        until isDone: @escaping @MainActor () -> Bool,
        changes: AsyncStream<Void>,
        timeout: TimeInterval
    ) async {
        guard !isDone() else {
            return
        }
        await firstResult(within: timeout, orElse: ()) {
            for await _ in changes where isDone() {
                return
            }
        }
    }
}
