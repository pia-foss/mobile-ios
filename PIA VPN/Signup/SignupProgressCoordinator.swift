//
//  SignupProgressCoordinator.swift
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
import PIALibrary
import PIASignup
import UIKit

/// Creates the account for a purchase (or a restored one), then collects its email if it has none.
///
/// Presents its own full-screen navigation, so the person can't leave while the account is being
/// created. Ends with `.didAuthenticate`, or with no output when the person closes it after a
/// failure. Either way the stream completes, so whoever awaits the flow is never left waiting.
final class SignupProgressCoordinator: @MainActor FlowCoordinator {

    enum Output {
        case didAuthenticate(user: UserAccount, topViewController: UIViewController)
    }

    private let request: SignupRequest
    private let accountProvider: AccountProvider
    private weak var presenter: UIViewController?
    private weak var navigation: UINavigationController?
    private weak var host: UIViewController?
    private let subject = PassthroughSubject<Output, Never>()

    var output: AnyPublisher<Output, Never> { subject.eraseToAnyPublisher() }

    init(request: SignupRequest, accountProvider: AccountProvider, presenter: UIViewController) {
        self.request = request
        self.accountProvider = accountProvider
        self.presenter = presenter
    }

    @MainActor
    func start() {
        guard let presenter else {
            subject.send(completion: .finished)
            return
        }

        let request = request
        let accountProvider = accountProvider
        let view = SignupProgressView(
            dependencies: .live(
                signup: {
                    await withCheckedContinuation { continuation in
                        accountProvider.signup(with: request) { user, error in
                            guard let user else {
                                continuation.resume(returning: .failure(error ?? ClientError.unexpectedReply))
                                return
                            }
                            continuation.resume(returning: .success(user))
                        }
                    }
                },
                emit: { [weak self] in self?.handle($0) }
            )
        )
        let host = BrandedHostingController(rootView: view)
        let navigation = UINavigationController(rootViewController: host)
        navigation.modalPresentationStyle = .fullScreen
        self.host = host
        self.navigation = navigation
        presenter.present(navigation, animated: true)
    }

    @MainActor
    func handle(_ output: SignupProgress.Output) {
        switch output {
        case .didSignup(let user):
            guard let navigation, let host else {
                subject.send(completion: .finished)
                return
            }
            if let email = user.info?.email, !email.isEmpty {
                subject.send(.didAuthenticate(user: user, topViewController: host))
                subject.send(completion: .finished)
            } else {
                collectEmail(for: user, in: navigation)
            }

        case .close:
            navigation?.dismiss(animated: true)
            subject.send(completion: .finished)
        }
    }

    @MainActor
    private func collectEmail(for user: UserAccount, in navigation: UINavigationController) {
        let coordinator = AddEmailAfterPurchaseCoordinator(
            user: user,
            accountProvider: accountProvider,
            navigation: navigation
        )
        Task { @MainActor [weak self] in
            let output = await coordinator.startAsync()
            guard let self else { return }
            if case .finished(let topViewController)? = output {
                subject.send(.didAuthenticate(user: user, topViewController: topViewController))
            }
            subject.send(completion: .finished)
        }
    }
}
