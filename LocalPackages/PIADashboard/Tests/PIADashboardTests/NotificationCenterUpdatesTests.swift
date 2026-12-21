//
//  NotificationCenterUpdatesTests.swift
//  PIADashboardTests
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

#if os(iOS)
    import Foundation
    import Testing

    @testable import PIADashboard

    @MainActor
    struct NotificationCenterUpdatesTests {
        @MainActor
        private final class Counter {
            var value = 0
        }

        @Test("notifications the filter rejects do not fire an update")
        func filteredNotificationsAreSkipped() async throws {
            let name = Notification.Name("NotificationCenterUpdatesTests.\(UUID().uuidString)")
            let center = NotificationCenter.default
            let counter = Counter()
            let updates = center.updates(named: name) { $0.userInfo?["skip"] == nil }
            let reader = Task { @MainActor in
                for await _ in updates {
                    counter.value += 1
                }
            }
            defer { reader.cancel() }

            // The stream subscribes asynchronously: post until it hears one.
            for _ in 0..<50 where counter.value == 0 {
                center.post(name: name, object: nil)
                try await Task.sleep(for: .milliseconds(20))
            }
            try #require(counter.value > 0)
            try await Task.sleep(for: .milliseconds(100))
            let baseline = counter.value

            for _ in 0..<3 {
                center.post(name: name, object: nil, userInfo: ["skip": true])
            }
            try await Task.sleep(for: .milliseconds(100))
            #expect(counter.value == baseline)

            center.post(name: name, object: nil)
            for _ in 0..<50 where counter.value == baseline {
                try await Task.sleep(for: .milliseconds(20))
            }
            #expect(counter.value == baseline + 1)
        }
    }
#endif
