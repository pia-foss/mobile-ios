//
//  DedicatedIPViewModel.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 16/2/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIADedicatedIP
import PIALibrary
import PIALocalizations

struct DedicatedIpData {
    let id = UUID()
    let title: String
    let description: String
}

private let log = PIALogger.logger(for: DedicatedIPViewModel.self)

final class DedicatedIPViewModel: ObservableObject {
    @Published var dedicatedIPStats: [DedicatedIpData] = []
    @Published var shouldShowErrorMessage: Bool = false
    @Published var showActivatedDialog: Bool = false

    private let getDedicatedIp: GetDedicatedIpUseCaseType
    private let activateDIPToken: ActivateDIPTokenUseCaseType
    private let removeDIPToken: RemoveDIPUseCaseType

    init(getDedicatedIp: GetDedicatedIpUseCaseType, activateDIPToken: ActivateDIPTokenUseCaseType, removeDIPToken: RemoveDIPUseCaseType) {
        self.getDedicatedIp = getDedicatedIp
        self.activateDIPToken = activateDIPToken
        self.removeDIPToken = removeDIPToken
    }

    func onAppear() {
        guard let server = getDedicatedIp(),
            let dedicatedIP = server.dedicatedIP,
            let dipStatusString = server.dipStatus?.getStatus()
        else {
            Task { @MainActor in
                dedicatedIPStats = []
            }
            return
        }
        Task { @MainActor in
            dedicatedIPStats = [
                DedicatedIpData(title: L10n.Settings.Dedicatedip.Stats.dedicatedip, description: dipStatusString),
                DedicatedIpData(title: L10n.Settings.Dedicatedip.Stats.ip, description: dedicatedIP),
                DedicatedIpData(title: L10n.Settings.Dedicatedip.Stats.location, description: server.name + " (\(server.country))")
            ]
        }
    }

    func activateDIP(token: String) async {
        guard !token.isEmpty else {
            log.error("DIP activation failed: empty token")
            Task { @MainActor in
                shouldShowErrorMessage = true
            }
            return
        }

        log.info("DIP activation requested")
        switch await activateDIPToken(token: token) {
        case .success:
            log.info("DIP activated successfully")
            Task { @MainActor in
                onAppear()
                showActivatedDialog = true
            }
        case .failure(let error):
            log.error("DIP activation failed: \(error)")
            Task { @MainActor in
                shouldShowErrorMessage = true
            }
        }
    }

    func removeDIP() async {
        log.info("DIP removal requested")
        switch await removeDIPToken() {
        case .failure(let error):
            log.error("Error removing dedicated IP \(error)")
            Task { @MainActor in
                shouldShowErrorMessage = true
            }
        case .success:
            log.info("DIP removed successfully")
            dedicatedIPStats = []
        }
    }
}
