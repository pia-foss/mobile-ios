//
//  KapePlatformSDKTunnelProfile+IPC.swift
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

import NetworkExtension

/// Questions the app asks the PacketTunnel extension, over `sendProviderMessage`.
///
/// Each one encodes a `PIAPacketTunnelRequest` and decodes the reply; the payload types live
/// alongside that enum in `KapePlatformSDK/IPC/`. All of them answer "nothing" rather than failing
/// when no tunnel process is running, since being disconnected is the ordinary case, not an error.
///
/// Commands are deliberately not here: `sendSwitchLocationMessage` stays next to `connect`, its only
/// caller, because it is a step of connecting rather than a query with a reply.
extension KapePlatformSDKTunnelProfile {

    @MainActor
    public func requestLog() async throws -> String? {
        guard let response = try await sendMessage(.requestLog),
            let log = String(data: response, encoding: .utf8), !log.isEmpty
        else {
            return nil
        }
        return log
    }

    @MainActor
    public func requestDataUsage() async throws -> Usage? {
        guard let response = try await sendMessage(.dataUsage),
            let usage = try? JSONDecoder().decode(PIADataUsage.self, from: response)
        else {
            return nil
        }
        return Usage(uploaded: usage.bytesSent, downloaded: usage.bytesReceived)
    }

    @MainActor
    public func requestConnectionConfigurations() async throws -> [PIAConnectionConfiguration]? {
        guard let response = try await sendMessage(.connectionConfigurations) else {
            return nil
        }
        return try? JSONDecoder().decode([PIAConnectionConfiguration].self, from: response)
    }

    /// Sends `request` to the running tunnel and returns its reply, `nil` when there is no tunnel
    /// session or the tunnel sends nothing back.
    ///
    /// `sendProviderMessage` has no async form, so its reply is bridged with a continuation.
    /// An unresponsive extension may never reply: callers that can't wait forever race this
    /// against a timeout (`VPNProvider.tunnelLog(timeout:)`).
    @MainActor
    private func sendMessage(_ request: PIAPacketTunnelRequest) async throws -> Data? {
        // Read-only: the static lookup, so this poll does not rebind `native` (see `find`).
        let vpn = try await KapePlatformSDKTunnelProfile.find(withBundleIdentifier: providerBundleIdentifier)
        guard let session = vpn.connection as? NETunnelProviderSession else {
            return nil
        }
        let data = try JSONEncoder().encode(request)
        return try await withCheckedThrowingContinuation { continuation in
            do {
                try session.sendProviderMessage(data) { response in
                    continuation.resume(returning: response)
                }
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}
