//
//  PIAWelcomeViewController.swift
//  PIALibrary-iOS
//
//  Created by Davide De Rosa on 10/19/17.
//  Copyright © 2020 Private Internet Access, Inc.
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

import PIAAssetsMobile
import PIALibrary
import PIALocalizations
import PIAUIKit
import UIKit

/**
 The welcome view controller is a graphic gateway to the PIA services.
 */
public class PIAWelcomeViewController: AutolayoutViewController, WelcomeCompletionDelegate, ConfigurationAccess, InAppAccess, BrandableNavigationBar {

    @IBOutlet private weak var buttonCancel: UIButton!

    var preset = Preset()  // TODO: should be made private when segue navigation is removed

    weak var delegate: PIAWelcomeViewControllerDelegate?

    /**
     Creates a wrapped `PIAWelcomeViewController` ready for presentation.

     - Parameter preset: `Preset` to configure this controller with
     - Parameter delegate: The `PIAWelcomeViewControllerDelegate` to handle raised events
     */
    static func with(preset: Preset, delegate: PIAWelcomeViewControllerDelegate) -> UIViewController {
        let vc = StoryboardScene.Welcome.piaWelcomeViewController.instantiate()
        vc.preset = preset
        vc.delegate = delegate
        let nav = UINavigationController(rootViewController: vc)
        return nav
    }

    /// :nodoc:
    public override func viewDidLoad() {
        super.viewDidLoad()

        if preset.accountProvider.isLoggedIn {
            /// If the user is already logged in, this view controller should not have been presented.
            /// This can happen due to a race condition.
            /// We just dismiss it and it should trigger DashboardViewController's viewWillAppear,
            /// which will evaluate isLoggedIn as true and take another path.
            self.navigationController?.dismiss(animated: false)
            return
        }

        buttonCancel.isHidden = true
    }

    /// :nodoc:
    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !preset.openFromDashboard {
            self.navigationController?.setNavigationBarHidden(false, animated: true)
            self.navigationItem.leftBarButtonItem = UIBarButtonItem(
                image: Theme.current.palette.navigationBarBackIcon?.withRenderingMode(.alwaysOriginal),
                style: .plain,
                target: self,
                action: #selector(back(_:))
            )
            self.navigationItem.leftBarButtonItem?.accessibilityLabel = L10n.Welcome.Redeem.Accessibility.back
        } else {
            if preset.allowsCancel {
                self.navigationItem.leftBarButtonItem = UIBarButtonItem(
                    image: Asset.iconClose.image.withRenderingMode(.alwaysOriginal),
                    style: .plain,
                    target: self,
                    action: #selector(cancelClicked(_:))
                )
                self.navigationItem.leftBarButtonItem?.accessibilityLabel = L10n.Global.cancel
            }
        }
    }

    // MARK: Actions
    @objc private func cancelClicked(_ sender: Any?) {
        delegate?.welcomeControllerDidCancel(self)
    }

    /// :nodoc:
    public override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if let vc = segue.destination as? WelcomePageViewController {
            vc.config = WelcomePageViewController.Config(
                isExpired: preset.isExpired,
                accountProvider: preset.accountProvider,
                pages: preset.pages,
                completionDelegate: self,
            )
        }
    }

    // MARK: WelcomeCompletionDelegate

    func welcomeDidLogin(withUser user: UserAccount, topViewController: UIViewController) {
        delegate?.welcomeController(self, didLoginWith: user, topViewController: topViewController)
    }

    func welcomeDidSignup(withUser user: UserAccount, topViewController: UIViewController) {
        delegate?.welcomeController(self, didSignupWith: user, topViewController: topViewController)
    }

    // MARK: Restylable

    /// :nodoc:
    public override func viewShouldRestyle() {
        super.viewShouldRestyle()
        if !preset.isExpired {
            navigationItem.titleView = NavigationLogoView(logo: Theme.current.palette.logo)
        } else {
            navigationItem.title = L10n.Welcome.Upgrade.header
        }
        Theme.current.applyPrincipalBackground(view)
        Theme.current.applyNavigationBarStyle(to: self)
        Theme.current.applyCancelButton(buttonCancel, appearance: .dark)
    }
}

/// Receives events from a `PIAWelcomeViewController`.
public protocol PIAWelcomeViewControllerDelegate: AnyObject {

    /**
     Invoked after a successful login.

     - Parameter welcomeController: The delegating controller
     - Parameter user: The logged in `UserAccount`
     */
    func welcomeController(_ welcomeController: PIAWelcomeViewController, didLoginWith user: UserAccount, topViewController: UIViewController)

    /**
     Invoked after a successful signup.

     - Parameter welcomeController: The delegating controller
     - Parameter user: The signed up `UserAccount`
     */
    func welcomeController(_ welcomeController: PIAWelcomeViewController, didSignupWith user: UserAccount, topViewController: UIViewController)

    /**
     Invoked after a cancel.

     - Parameter welcomeController: The delegating controller
     */
    func welcomeControllerDidCancel(_ welcomeController: PIAWelcomeViewController)
}

public extension PIAWelcomeViewControllerDelegate {
    func welcomeControllerDidCancel(_ welcomeController: PIAWelcomeViewController) {}
}

protocol WelcomeCompletionDelegate: AnyObject {
    func welcomeDidLogin(withUser user: UserAccount, topViewController: UIViewController)
    func welcomeDidSignup(withUser user: UserAccount, topViewController: UIViewController)
}
