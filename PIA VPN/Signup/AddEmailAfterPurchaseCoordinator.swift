//
//  AddEmailAfterPurchaseCoordinator.swift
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
import PIAAccountDetails
import PIALibrary
import SwiftUI
import UIKit

/// Asks the account a purchase just created for its email, then shows its credentials.
///
/// Takes over the sign-up navigation, replacing the in-progress screen so there is no way back to
/// it. Every flow that ends in `SignupInProgressViewController` runs it, through `run(for:...)`:
/// `SignupCoordinator` (purchase), `LoginCoordinator` (restored purchase) and the legacy
/// `PurchaseViewController` (trial upgrade, expired account).
///
/// The screen offers no way out but finishing, so `.finished` is the only output. Any other end of
/// the screen still completes the stream, so whoever awaits the flow is never left waiting.
final class AddEmailAfterPurchaseCoordinator: @MainActor FlowCoordinator {

    enum Output {
        /// The email step is over; the flow continues from `topViewController`.
        case finished(topViewController: UIViewController)
    }

    private let user: UserAccount
    private let accountProvider: AccountProvider
    private weak var navigation: UINavigationController?
    private weak var host: UIViewController?
    private let subject = PassthroughSubject<Output, Never>()

    var output: AnyPublisher<Output, Never> { subject.eraseToAnyPublisher() }

    init(user: UserAccount, accountProvider: AccountProvider, navigation: UINavigationController) {
        self.user = user
        self.accountProvider = accountProvider
        self.navigation = navigation
    }

    @MainActor
    func start() {
        guard let navigation else {
            subject.send(completion: .finished)
            return
        }

        let view = AddEmailView(
            email: nil,
            origin: .purchase,
            dependencies: .afterPurchase(
                accountProvider: accountProvider,
                credentials: AddEmail.Credentials(
                    username: user.credentials.username,
                    password: user.credentials.password
                ),
                storedAppleIDEmail: { Client.preferences.signInWithAppleFakeEmail },
                storeAppleIDEmail: { email in
                    let preferences = Client.preferences.editable()
                    preferences.signInWithAppleFakeEmail = email
                    preferences.commit()
                },
                emit: { [weak self] in self?.handle($0) }
            )
        )
        let host = UIHostingController(rootView: view)
        self.host = host
        navigation.setNavigationBarHidden(true, animated: false)
        navigation.setViewControllers([host], animated: true)
    }

    @MainActor
    func handle(_ output: AddEmail.Output) {
        switch output {
        case .finished:
            if let topViewController = host ?? navigation {
                subject.send(.finished(topViewController: topViewController))
            }
        case .loggedOut:
            // Not offered after a purchase; ends the flow without a result rather than hanging.
            break
        }
        subject.send(completion: .finished)
    }
}

extension AddEmailAfterPurchaseCoordinator {
    /// Runs the email step on `navigation` for the account sign-up just created, then hands
    /// `completion` the screen the flow continues from. The task keeps the coordinator alive.
    @MainActor
    static func run(
        for user: UserAccount,
        accountProvider: AccountProvider,
        in navigation: UINavigationController,
        completion: @escaping @MainActor (UIViewController) -> Void
    ) {
        let coordinator = AddEmailAfterPurchaseCoordinator(
            user: user,
            accountProvider: accountProvider,
            navigation: navigation
        )
        Task { @MainActor in
            guard case .finished(let topViewController)? = await coordinator.startAsync() else { return }
            completion(topViewController)
        }
    }
}
