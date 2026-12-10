//
//  ModalPresentation.swift
//  PIA VPN
//
//  Created by Davide De Rosa on 12/25/17.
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

import PIALibrary
import PIALocalizations
import UIKit

/// A screen that `ModalPresentation` can present and that closes itself.
public protocol ModalController: AnyObject {

    /// Closes the screen.
    func dismissModal()

    /// Closes the screen, then runs `completion`.
    func dismissModal(completion: (() -> Void)?)
}

/// Presents a modal screen in a navigation controller with a close button: a form sheet on regular width,
/// full screen otherwise.
@MainActor
enum ModalPresentation {

    static func configureAndPresent<Modal>(
        modal: Modal,
        from source: UIViewController,
        animated: Bool = true,
    ) where Modal: UIViewController & ModalController {
        modal.navigationItem.leftBarButtonItem = UIBarButtonItem(
            systemItem: .close,
            primaryAction: UIAction { [weak modal] _ in
                modal?.dismissModal()
            },
        )
        modal.navigationItem.leftBarButtonItem?.accessibilityLabel = L10n.Global.close

        let nav = UINavigationController(rootViewController: modal)
        NavigationBarStyle.paint(nav.navigationBar)

        if source.traitCollection.horizontalSizeClass == .regular {
            nav.modalPresentationStyle = .formSheet
            nav.isModalInPresentation = true
        } else {
            nav.modalPresentationStyle = .overFullScreen
        }

        if let coordinator = source.transitionCoordinator {
            coordinator.animate(
                alongsideTransition: { (context) in
                    source.present(nav, animated: animated, completion: nil)
                }, completion: nil)
        } else {
            source.present(nav, animated: animated, completion: nil)
        }
    }
}
