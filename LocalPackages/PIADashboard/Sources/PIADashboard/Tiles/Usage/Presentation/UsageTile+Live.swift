//
//  UsageTile+Live.swift
//  PIADashboard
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
    import PIALibrary

    extension UsageTile.Dependencies {

        @MainActor
        public static var live: Self {
            Self(
                traffic: {
                    await withCheckedContinuation { continuation in
                        Client.providers.vpnProvider.dataUsage { usage, _ in
                            let traffic = usage.map { UsageTile.Traffic(downloaded: $0.downloaded, uploaded: $0.uploaded) }
                            continuation.resume(returning: traffic ?? .zero)
                        }
                    }
                },
                trafficUpdates: {
                    // A burst of notifications while a request is in flight needs only one more request.
                    AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
                        let task = Task {
                            for await _ in NotificationCenter.default.notifications(named: .PIAVPNUsageUpdate) {
                                continuation.yield()
                            }
                        }
                        continuation.onTermination = { _ in task.cancel() }
                    }
                }
            )
        }
    }
#endif
