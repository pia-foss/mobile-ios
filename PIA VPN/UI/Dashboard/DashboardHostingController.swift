//
//  DashboardHostingController.swift
//  PIA VPN
//
//  Created on 09/12/26.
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

import PIAAssetsMobile
import PIADashboard
import PIALibrary
import PIASwiftUI
import SwiftUI
import UIKit

/// Hosts `DashboardView` for `DashboardCoordinator`. It only does what needs UIKit: the status header in the
/// navigation bar, the status bar and the loading spinner. It never decides what to show next; it reports its
/// appearance through closures the coordinator sets.
@MainActor
final class DashboardHostingController: UIHostingController<DashboardView>, @MainActor AnimatingLoadingDelegate {

    var onWillAppear: (() -> Void)?
    var onDidAppear: (() -> Void)?

    private let titleLabel = UILabel()
    private var headerStyle: Dashboard.HeaderStyle?
    private var loadingViewController: LoadingViewController?

    override init(rootView: DashboardView) {
        super.init(rootView: rootView)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        headerStyle?.statusBarStyle ?? super.preferredStatusBarStyle
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // A screen pushed or presented in the meantime may have restyled the shared bar.
        if let headerStyle {
            paintNavigationBar(headerStyle)
        }
        onWillAppear?()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        onDidAppear?()
    }

    // MARK: Header

    /// The status header lives in the navigation bar. It changes every second
    /// while connected, so the bar is only repainted when its colours change.
    func apply(_ style: Dashboard.HeaderStyle) {
        let previous = headerStyle
        headerStyle = style

        titleLabel.text = style.title
        titleLabel.font = style.titleFont
        titleLabel.textColor = style.titleColor
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.sizeToFit()
        showTitleLabel()

        if previous?.barColors != style.barColors || previous?.tintColor != style.tintColor {
            paintNavigationBar(style)
        }
        if previous?.statusBarStyle != style.statusBarStyle {
            setNeedsStatusBarAppearanceUpdate()
        }
    }

    private func paintNavigationBar(_ style: Dashboard.HeaderStyle) {
        guard let navigationBar = navigationController?.navigationBar else { return }
        NavigationBarStyle.paint(navigationBar, tintColor: style.tintColor, barColors: style.barColors)
    }

    private func showTitleLabel() {
        #if targetEnvironment(macCatalyst)
            if #available(iOS 16.0, *) {
                guard navigationItem.centerItemGroups.isEmpty else { return }
                let title = UIBarButtonItem(customView: titleLabel)
                if #available(macCatalyst 26.0, *) {
                    title.hidesSharedBackground = true
                }
                navigationItem.centerItemGroups = [.fixedGroup(items: [title])]
            } else if navigationItem.titleView !== titleLabel {
                navigationItem.titleView = titleLabel
            }
        #else
            if navigationItem.titleView !== titleLabel {
                navigationItem.titleView = titleLabel
            }
        #endif
    }

    // MARK: Loading

    /// A spinner over the window, which ignores touches meanwhile.
    func showLoadingAnimation() {
        guard loadingViewController == nil, let window = view.window else { return }
        window.isUserInteractionEnabled = false

        let loading = LoadingViewController(image: Asset.piaSpinner.swiftUIImage)
        loading.view.translatesAutoresizingMaskIntoConstraints = false
        window.addSubview(loading.view)
        NSLayoutConstraint.activate([
            loading.view.centerXAnchor.constraint(equalTo: window.centerXAnchor),
            loading.view.centerYAnchor.constraint(equalTo: window.centerYAnchor),
            loading.view.widthAnchor.constraint(equalTo: window.widthAnchor, multiplier: 0.25),
            loading.view.heightAnchor.constraint(equalTo: loading.view.widthAnchor)
        ])
        loadingViewController = loading
    }

    func hideLoadingAnimation() {
        guard let loadingViewController else { return }
        loadingViewController.view.window?.isUserInteractionEnabled = true
        loadingViewController.view.removeFromSuperview()
        self.loadingViewController = nil
    }
}
