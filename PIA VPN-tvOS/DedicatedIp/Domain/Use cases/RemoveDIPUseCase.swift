//
//  RemoveDIPUseCase.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 19/2/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIADashboard
import PIADedicatedIP
import PIAFavorites
import PIALibrary

private let log = PIALogger.logger(for: RemoveDIPUseCase.self)

final class RemoveDIPUseCase: RemoveDIPUseCaseType {
    private let serverProvider: ServerProvider
    private let favoriteRegionsUseCase: FavoriteRegionUseCaseType
    private let getDedicatedIP: GetDedicatedIpUseCaseType
    private let vpnConnectionUseCase: VpnConnectionUseCaseType
    private let selectedServer: ClientPreferencesType

    init(serverProvider: ServerProvider, favoriteRegionsUseCase: FavoriteRegionUseCaseType, getDedicatedIP: GetDedicatedIpUseCaseType, vpnConnectionUseCase: VpnConnectionUseCaseType, selectedServer: ClientPreferencesType) {
        self.serverProvider = serverProvider
        self.favoriteRegionsUseCase = favoriteRegionsUseCase
        self.getDedicatedIP = getDedicatedIP
        self.vpnConnectionUseCase = vpnConnectionUseCase
        self.selectedServer = selectedServer
    }

    func callAsFunction() async -> Result<Void, RemoveDedicatedIPError> {
        guard let dedicatedIPServer = getDedicatedIP(),
            let dipToken = dedicatedIPServer.dipToken
        else {
            return .failure(.doesntHaveOne)
        }

        log.info("Removing DIP token")
        let selectedServer = selectedServer.selectedServer
        if selectedServer.dipToken == dedicatedIPServer.dipToken {
            log.info("DIP server was selected, disconnecting VPN from \(dedicatedIPServer)")
            do {
                try await vpnConnectionUseCase.disconnect()
            } catch {
                return .failure(.disconect(error))
            }
        }

        do {
            try favoriteRegionsUseCase.removeFromFavorites(dedicatedIPServer.identifier, isDipServer: true)
        } catch {
            return .failure(.favorite(error))
        }
        serverProvider.removeDIPToken(dipToken)

        #if os(iOS)
            DispatchQueue.main.async { Macros.postNotification(.PIAServerHasBeenUpdated) }
        #endif

        return .success(())
    }
}
