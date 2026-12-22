//
//  PersistenceConcurrencyTests.swift
//  PIALibraryTests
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
import Testing

@testable import PIALibrary

/// Hammers the stores from many tasks at once. A data race here crashes, or shows up under the
/// Thread Sanitizer, rather than failing an expectation.
@Suite("Persistence concurrency")
struct PersistenceConcurrencyTests {

    @Test("Pings written from many tasks keep the fastest one per server")
    func concurrentPings() async {
        let suiteName = "PersistenceConcurrencyTests.\(UUID().uuidString)"
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }
        let store = UserDefaultsStore(group: suiteName)

        await withTaskGroup(of: Void.self) { group in
            for ping in 1...500 {
                group.addTask {
                    store.setPing(ping, forServerIdentifier: "server-\(ping % 5)")
                    _ = store.ping(forServerIdentifier: "server-\(ping % 5)")
                    if ping % 50 == 0 {
                        store.serializePings()
                    }
                }
            }
        }

        for index in 0..<5 {
            // The fastest ping for "server-N" is N, or 5 for "server-0".
            #expect(store.ping(forServerIdentifier: "server-\(index)") == (index == 0 ? 5 : index))
        }
    }

    @Test("The transient store takes writes and reads from many tasks, then resets")
    func concurrentTransientState() async {
        let store = MemoryStore()

        await withTaskGroup(of: Void.self) { group in
            for index in 0..<500 {
                group.addTask {
                    store.vpnStatus = index.isMultiple(of: 2) ? .connected : .disconnected
                    store.isNetworkReachable = index.isMultiple(of: 3)
                    store.vpnIP = "10.0.0.\(index % 255)"
                    _ = store.vpnStatus
                    _ = store.isInternetReachable
                    _ = store.vpnIP
                }
            }
        }

        store.reset()
        #expect(store.vpnStatus == .disconnected)
        #expect(store.isNetworkReachable == false)
        #expect(store.isInternetReachable == true)
        #expect(store.vpnIP == nil)
        #expect(store.activeVPNProfile == nil)
    }
}
