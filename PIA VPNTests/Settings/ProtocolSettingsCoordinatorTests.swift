//
//  ProtocolSettingsCoordinatorTests.swift
//  PIA VPNTests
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

import PIALibrary
import PIASettings
import UIKit
import XCTest

@testable import PIA_VPN

/// Protocol edits stay pending until Settings closes, so they must not post `.PIASettingsHaveChanged`:
/// the dashboard acts on it, and its alert closes Settings before the edits are committed.
@MainActor
final class ProtocolSettingsCoordinatorTests: XCTestCase {

    private var pendingPreferences: Client.Preferences.Editable!
    private var delegate: SettingsDelegateSpy!
    private var coordinator: ProtocolSettingsCoordinator!
    private var observers: [NSObjectProtocol] = []
    private var committedSignals = 0
    private var pendingSignals = 0

    override func setUp() {
        super.setUp()
        pendingPreferences = Client.preferences.editable()
        pendingPreferences.vpnType = KapePlatformSDKVPNType.openVPN.rawValue
        delegate = SettingsDelegateSpy()
        coordinator = ProtocolSettingsCoordinator(
            parent: UINavigationController(),
            pendingPreferences: pendingPreferences,
            settingsDelegate: delegate
        )
        observers = [
            NotificationCenter.default.addObserver(forName: .PIASettingsHaveChanged, object: nil, queue: nil) {
                [weak self] _ in
                MainActor.assumeIsolated {
                    self?.committedSignals += 1
                }
            },
            NotificationCenter.default.addObserver(forName: .PIAPendingSettingsHaveChanged, object: nil, queue: nil) {
                [weak self] _ in
                MainActor.assumeIsolated {
                    self?.pendingSignals += 1
                }
            }
        ]
    }

    override func tearDown() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        coordinator = nil
        delegate = nil
        pendingPreferences = nil
        super.tearDown()
    }

    func testPickingAProtocolOnlyChangesThePendingPreferences() {
        let savedVPNType = Client.preferences.vpnType

        coordinator.makeDependencies().setVPNProtocol(.wireGuard)

        XCTAssertEqual(pendingPreferences.vpnType, KapePlatformSDKVPNType.wireGuard.rawValue)
        XCTAssertEqual(Client.preferences.vpnType, savedVPNType)
        XCTAssertEqual(delegate.resetProtocolSettingsCalls, 1)
        XCTAssertEqual(committedSignals, 0)
        XCTAssertEqual(pendingSignals, 1)
    }

    func testOpenVPNEditsOnlySignalPendingChanges() {
        let dependencies = coordinator.makeDependencies()

        dependencies.setTransport(.tcp)
        dependencies.setRemotePort(443)
        dependencies.setCipher(AppConstants.OpenVPNCrypto.default.rawValue)

        XCTAssertEqual(delegate.socketTypes, [AppConstants.OpenVPNSocketType.tcp.rawValue])
        XCTAssertEqual(delegate.remotePorts, [443])
        XCTAssertEqual(delegate.encryptions, [AppConstants.OpenVPNCrypto.default.rawValue])
        XCTAssertEqual(committedSignals, 0)
        XCTAssertEqual(pendingSignals, 3)
    }
}

@MainActor
private final class SettingsDelegateSpy: SettingsDelegate {
    private(set) var resetProtocolSettingsCalls = 0
    private(set) var socketTypes: [String?] = []
    private(set) var remotePorts: [UInt16] = []
    private(set) var encryptions: [String] = []

    func savePreferences() {}

    func resetProtocolSettings() {
        resetProtocolSettingsCalls += 1
    }

    func updateSocketType(socketType: String?) {
        socketTypes.append(socketType)
    }

    func updateRemotePort(port: UInt16) {
        remotePorts.append(port)
    }

    func updateDataEncryption(encryption value: String) {
        encryptions.append(value)
    }

    func updateDNS(key: String) {}
}
