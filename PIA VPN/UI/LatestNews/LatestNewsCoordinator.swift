//
//  LatestNewsCoordinator.swift
//  PIA VPN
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

import Combine
import CoreArchitecture
import PIALatestNews
import PIALibrary
import SwiftUI
import UIKit

/// Shows news cards over the presenter and finishes once they are closed.
@MainActor
final class LatestNewsCoordinator: @MainActor FlowCoordinator {
    private weak var presenter: UIViewController?
    private weak var host: UIViewController?
    private let cards: [LatestNews.Card]
    private let subject = PassthroughSubject<Void, Never>()

    var output: AnyPublisher<Void, Never> { subject.eraseToAnyPublisher() }

    init(presenter: UIViewController, cards: [LatestNews.Card]) {
        self.presenter = presenter
        self.cards = cards
    }

    func start() {
        guard let presenter, !cards.isEmpty else {
            subject.send(completion: .finished)
            return
        }

        let view = LatestNewsView(
            cards: cards,
            dependencies: .init(emit: { [weak self] in self?.handle($0) })
        )
        let host = LatestNewsHostingController(rootView: view)
        host.view.backgroundColor = .clear
        host.modalPresentationStyle = .overCurrentContext
        self.host = host
        presenter.present(host, animated: true)
    }

    private func handle(_ output: LatestNews.Output) {
        switch output {
        case .close:
            dismiss()
        case .activate(.wireGuard):
            dismiss(then: Self.activateWireGuard)
        case .open(let url):
            UIApplication.shared.open(url)
        }
    }

    private func dismiss(then completion: (@MainActor () -> Void)? = nil) {
        guard let host else {
            subject.send(completion: .finished)
            return
        }
        host.dismiss(animated: true) { [subject] in
            completion?()
            subject.send(completion: .finished)
        }
    }

    private static func activateWireGuard() {
        guard let top = RootCoordinator.shared.topPresentedViewController() else { return }

        if top is SettingsHostingController {
            NotificationCenter.default.post(name: .RefreshWireGuardSettings, object: nil)
        } else if Client.providers.vpnProvider.isVPNConnected {
            NotificationCenter.default.post(name: .OpenSettingsAndActivateWireGuard, object: nil)
        } else {
            selectWireGuard()
            NotificationCenter.default.post(name: .OpenSettings, object: nil)
        }
    }

    private static func selectWireGuard() {
        let preferences = Client.preferences.editable()
        preferences.vpnType = KapePlatformSDKVPNType.wireGuard.rawValue
        preferences.commit()

        Macros.postNotification(.PIASettingsHaveChanged)
        Macros.postNotification(.ReloadSettings)
        Macros.postNotification(.ResetSettingsNavigationStack)
    }
}

/// Its own type so the app delegate can keep the cards in portrait.
final class LatestNewsHostingController: UIHostingController<LatestNewsView> {}

extension LatestNewsHostingController: PortraitLockedViewController {}
