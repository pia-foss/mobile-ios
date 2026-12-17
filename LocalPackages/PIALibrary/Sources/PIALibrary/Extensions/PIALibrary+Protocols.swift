//
//  PIALibrary+Protocols.swift
//  PIALibrary
//
//  Created by Mario on 24/03/2026.
//  Copyright © 2026 Private Internet Access, Inc.
//

import Foundation

public protocol ServerType: Sendable {
    var id: ObjectIdentifier { get }
    var name: String { get }
    var identifier: String { get }
    var regionIdentifier: String { get }
    var country: String { get }
    var geo: Bool { get }
    var pingTime: Int? { get }
    var isAutomatic: Bool { get }
    var dipToken: String? { get }
    var dedicatedIP: String? { get }
    var dipStatus: DedicatedIPStatus? { get }
    func hasEndpoints(for vpnType: String) -> Bool
}

extension Server: ServerType {
    static let automaticIdentifier = "auto"

    public var id: ObjectIdentifier {
        ObjectIdentifier(self)
    }

    public var isAutomatic: Bool {
        identifier == Server.automaticIdentifier
    }

    public var dedicatedIP: String? {
        (wireGuardAddressesForUDP ?? openVPNAddressesForUDP)?.first?.ip
    }
}

public protocol DedicatedIPStatusType {
    func getStatus() -> String
}

public protocol ServerProviderType: Sendable {
    var historicalServersType: [ServerType] { get }
    var targetServerType: ServerType { get throws }
    var currentServersType: [ServerType] { get }
}

public protocol VPNStatusProviderType {
    var vpnStatus: VPNStatus { get }
    func connect(_ callback: SuccessLibraryCallback?)
    func disconnect(_ callback: SuccessLibraryCallback?)
    func changeServer(_ callback: SuccessLibraryCallback?)

}

extension DefaultVPNProvider: VPNStatusProviderType {}

extension MockVPNProvider: VPNStatusProviderType {}
