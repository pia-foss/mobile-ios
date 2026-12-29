//
//  GetDedicatedIpUseCase.swift
//  PIADedicatedIP
//
//  Created by Said Rehouni on 18/2/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

public protocol GetDedicatedIpUseCaseType: Sendable {
    func callAsFunction() -> ServerType?
    func isDedicatedIp(_ server: ServerType) -> Bool
}

public final class GetDedicatedIpUseCase: GetDedicatedIpUseCaseType {
    private let serverProvider: ServerProvider

    public init(serverProvider: ServerProvider) {
        self.serverProvider = serverProvider
    }

    public func callAsFunction() -> ServerType? {
        let dipTokens = serverProvider.dipTokens ?? []
        return serverProvider.currentServers
            .first { server in server.dipToken.map(dipTokens.contains) ?? false }
    }

    public func isDedicatedIp(_ server: ServerType) -> Bool {
        guard let currentDipServer = callAsFunction() else { return false }
        return server.dipToken != nil && server.identifier == currentDipServer.identifier
    }
}
