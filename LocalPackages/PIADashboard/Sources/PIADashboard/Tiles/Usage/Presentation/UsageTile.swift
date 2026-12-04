//
//  UsageTile.swift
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

    /// The tile that shows how much the current VPN session has downloaded and uploaded.
    public enum UsageTile {

        /// Bytes sent through the tunnel in the current session.
        public struct Traffic: Equatable, Sendable {
            public var downloaded: UInt64
            public var uploaded: UInt64

            public init(downloaded: UInt64, uploaded: UInt64) {
                self.downloaded = downloaded
                self.uploaded = uploaded
            }

            public static let zero = Traffic(downloaded: 0, uploaded: 0)
        }

        public struct State: Equatable {
            public var traffic: Traffic

            public init(traffic: Traffic = .zero) {
                self.traffic = traffic
            }
        }

        public enum Action: Equatable {
            case onAppear
            case trafficLoaded(Traffic)
        }

        public struct Dependencies: Sendable {
            /// The current session's traffic, or `.zero` when there is no session.
            public var traffic: @MainActor () async -> Traffic
            /// Fires whenever the traffic may have changed.
            public var trafficUpdates: @MainActor () -> AsyncStream<Void>

            public init(
                traffic: @MainActor @escaping () async -> Traffic,
                trafficUpdates: @MainActor @escaping () -> AsyncStream<Void>
            ) {
                self.traffic = traffic
                self.trafficUpdates = trafficUpdates
            }
        }
    }
#endif
