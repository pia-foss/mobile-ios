import Foundation
import KapeVPN_PacketTunnel
import KapeVPN_WireGuard
import PIALibrary

final class PIAEndpointRepository: VpnConfigurationGenerator, Sendable {
    let logger = PIATunnelLogger(label: "PIAEndpointRepository")
    let latestBatch = LatestBatch()
    let queue: ConfigurationQueue
    private let wireGuardAuthenticator: any PacketTunnelWireguardAuthenticator
    private let isSharedStateUnreadable: @Sendable () -> Bool
    private let unreadablePollInterval: UInt64

    /// - Parameters:
    ///   - isSharedStateUnreadable: Whether the shared state exists but can't be read yet.
    ///   - unreadablePollInterval: Nanoseconds between checks while it can't.
    init(
        wireGuardAuthenticator: any PacketTunnelWireguardAuthenticator = PIAWireguardAuthenticator(),
        isSharedStateUnreadable: @escaping @Sendable () -> Bool = { PIATunnelSharedState.isConfigUnreadable() },
        unreadablePollInterval: UInt64 = 2 * NSEC_PER_SEC
    ) {
        self.wireGuardAuthenticator = wireGuardAuthenticator
        self.isSharedStateUnreadable = isSharedStateUnreadable
        self.unreadablePollInterval = unreadablePollInterval
        self.queue = ConfigurationQueue(logger: logger)
    }

    /// Hands out the batch one configuration at a time, authorized and ready to connect, building a
    /// new batch when it runs dry.
    func nextConfiguration() async throws -> (any VpnConfiguration)? {
        try await waitUntilSharedStateReadable()
        return try await queue.next(
            buildBatch: { await self.generateConfigurations() },
            authorize: { try await self.authorize($0) },
            didInstall: { await self.retain($0) }
        )
    }

    /// Before the first unlock after a reboot the shared state can't be read and would come back as
    /// defaults ("Automatic", no servers, no token), so wait for it rather than connect anywhere.
    /// iOS only: elsewhere there's no first-unlock lock, and a file that can't be opened would never
    /// become readable. Throws `CancellationError` when the tunnel stops meanwhile.
    func waitUntilSharedStateReadable() async throws {
        #if os(iOS) && !targetEnvironment(macCatalyst)
            guard isSharedStateUnreadable() else {
                return
            }
            logger.warning("Shared state can't be read yet — waiting for the device to be unlocked")
            while isSharedStateUnreadable() {
                try await Task.sleep(nanoseconds: unreadablePollInterval)
            }
            logger.info("Shared state readable — continuing")
        #endif
    }

    /// Drops what's left of the batch and supersedes a pull still in flight. Call before the session
    /// controller restarts for a new selection, which would otherwise keep connecting to the
    /// previous one.
    func reset() async {
        await queue.reset()
    }

    /// WireGuard exchanges keys with the server right before connecting; OpenVPN carries its
    /// credentials in the configuration already.
    func authorize(_ configuration: any VpnConfiguration) async throws -> any VpnConfiguration {
        guard let wireGuard = configuration as? KapeWireGuardConfig else {
            return configuration
        }
        return try await wireGuardAuthenticator.authorize(wireGuard, logger: logger)
    }

    /// Builds a batch from shared state. The queue retains it for the debug menu once installed, so a
    /// batch discarded after a location switch doesn't replace the current one there.
    func generateConfigurations() async -> [any VpnConfiguration] {
        let state = PIATunnelSharedState.read()
        logStateSummary(state)
        logConnectionSummary(state)
        let servers = await resolveServers(state: state)

        // Resolve the eligible servers, fastest first. A concrete region (or DIP) narrows this to a
        // single server; "Automatic" (no selected location) fans out across every online server so
        // the pecking order can draw its distinct endpoints from the lowest-latency ones.
        let eligible: [Server]
        if state.selectedDipServer != nil || state.selectedLocationId != nil {
            guard let server = state.selectedServer(in: servers) else {
                logger.error("No server could be resolved — returning no configurations")
                return []
            }
            logResolvedServer(server, state: state)
            eligible = [server]
        } else {
            eligible = serversByLatency(servers, state: state)
        }

        let batch = configurations(for: eligible, state: state)

        if batch.isEmpty {
            logger.error("Generated no configurations — the tunnel has nothing to attempt")
        } else {
            logger.info("Generated \(batch.count) configuration(s) across \(eligible.count) server(s)")
        }
        return batch
    }

    /// Builds the connection configurations across the eligible servers, honoring the selected protocol.
    private func configurations(for servers: [Server], state: PIATunnelSharedState.State) -> [any VpnConfiguration] {
        switch state.selectedProtocol {
        case .wireGuard:
            return servers.flatMap { generateWireGuardConfigurations(server: $0, state: state) }
        case .openVPN:
            return servers.flatMap { generateOpenVPNConfigurations(server: $0, state: state) }
        case .automatic:
            // Pecking order per country, built in `PIAEndpointRepository+PeckingOrder.swift`.
            // Transport and port are dictated by the pecking order, not the user's saved OpenVPN settings.
            return automaticConfigurations(servers: servers, state: state, order: peckingOrder(for: state))
        }
    }

    /// Orders the candidate servers fastest first for the "Automatic" fan-out.
    ///
    /// Only online, non-DIP servers are eligible. Servers with a measured latency
    /// (`state.latencyByServerId`, mirrored from the app's `ServersPinger`) sort ascending and ahead
    /// of unmeasured ones, which fall to the end — so an app-less or never-pinged state still yields a
    /// non-empty, ordered list rather than nothing.
    private func serversByLatency(_ servers: [Server], state: PIATunnelSharedState.State) -> [Server] {
        let candidates = servers.filter {
            $0.dipToken == nil && !$0.offline
        }

        // Explains the fan-out size, and whether the ordering means anything at all: with no measured
        // latencies the sort is arbitrary.
        let measured = candidates.filter { state.latencyByServerId[$0.identifier] != nil }.count
        let dropped = servers.count - candidates.count
        if candidates.isEmpty {
            logger.error("Automatic (no selection): no eligible servers — \(servers.count) server(s) all offline or DIP")
        } else {
            logger.info(
                "Automatic (no selection): \(candidates.count) eligible server(s), fastest first — "
                    + "\(dropped) dropped (offline/DIP), \(measured) with measured latency"
            )
        }

        return candidates.sorted { lhs, rhs in
            // Unmeasured servers sort to the end (treated as the slowest possible latency).
            let lhsLatency = state.latencyByServerId[lhs.identifier] ?? .max
            let rhsLatency = state.latencyByServerId[rhs.identifier] ?? .max
            return lhsLatency < rhsLatency
        }
    }

    /// Resolves the server list to draw endpoints from, reusing the file-backed cache while it is
    /// fresh and otherwise fetching a new list and persisting it for the next connect.
    ///
    /// Dedicated IP servers are per-user and not served by the public regions list, so for a DIP
    /// target we skip the fetch and use the shared-state list as-is (the app ships just the DIP
    /// server there). Otherwise: while `serversFetchedAt` is within the TTL we reuse `state.servers`
    /// without hitting the network; once stale (or never fetched) we fetch a fresh list, write it
    /// back to shared state — so the next process, including on-demand reconnects with no app
    /// running, reuses it — and only fall back to the existing list on failure.
    private func resolveServers(state: PIATunnelSharedState.State) async -> [Server] {
        if state.selectedDipServer != nil {
            logger.info("Dedicated IP target — using the app-provided server list as-is (no fetch)")
            return state.servers
        }

        if let fetchedAt = state.serversFetchedAt,
            Date().timeIntervalSince(fetchedAt) < PIATunnelSharedState.serversCacheTTL,
            !state.servers.isEmpty
        {
            logger.info(
                "Reusing cached server list — \(state.servers.count) server(s), "
                    + "fetched \(Int(Date().timeIntervalSince(fetchedAt)))s ago"
            )
            return state.servers
        }

        if let fetched = await Client.downloadServerList() {
            logger.info("Fetched fresh server list — \(fetched.count) server(s), caching it in shared state")
            PIATunnelSharedState.updateServers(fetched)
            return fetched
        }

        // Not routine — everything downstream now runs off a stale or unverified list, so log its age.
        let age = state.serversFetchedAt.map { "\(Int(Date().timeIntervalSince($0)))s old" } ?? "never fetched"
        logger.warning(
            "Server list fetch failed — falling back to the existing list in shared state "
                + "(\(state.servers.count) server(s), \(age))"
        )
        return state.servers
    }
}
