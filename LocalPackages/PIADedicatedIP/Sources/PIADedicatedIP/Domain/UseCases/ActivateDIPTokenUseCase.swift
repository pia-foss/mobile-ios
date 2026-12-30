//
//  ActivateDIPTokenUseCase.swift
//  PIADedicatedIP
//
//  Created by Said Rehouni on 14/2/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

private let log = PIALogger.logger(for: ActivateDIPTokenUseCase.self)

public protocol ActivateDIPTokenUseCaseType: Sendable {
    func callAsFunction(token: String) async -> Result<ServerType, DedicatedIPError>
}

/// Activates a Dedicated IP token. An account holds one Dedicated IP at a time, and a token the server
/// reports as expired or invalid fails with that reason.
public final class ActivateDIPTokenUseCase: ActivateDIPTokenUseCaseType {
    private let serverProvider: ServerProvider

    public init(serverProvider: ServerProvider) {
        self.serverProvider = serverProvider
    }

    public func callAsFunction(token: String) async -> Result<ServerType, DedicatedIPError> {
        log.info("Activating DIP token")
        let result = await activate(token: token)
        switch result {
        case .success:
            log.info("DIP token activated successfully")
        case .failure(let error):
            log.error("DIP token activation failed: \(error)")
        }
        return result
    }

    private func activate(token: String) async -> Result<ServerType, DedicatedIPError> {
        guard serverProvider.dipTokens?.isEmpty ?? true else {
            return .failure(.alreadyHasOne)
        }

        let server: Server
        do {
            server = try await serverProvider.activateDIPToken(token)
        } catch {
            return .failure(.generic(error))
        }

        guard server.dipStatus == .active else {
            return .failure((server.dipStatus ?? .error).toDedicatedIPError())
        }
        return .success(server)
    }
}

extension DedicatedIPStatus {
    fileprivate func toDedicatedIPError() -> DedicatedIPError {
        switch self {
        case .expired:
            return .expired
        case .invalid:
            return .invalid
        default:
            return .generic(nil)
        }
    }
}
