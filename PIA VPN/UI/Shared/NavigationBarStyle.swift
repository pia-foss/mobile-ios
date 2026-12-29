//
//  NavigationBarStyle.swift
//  PIA VPN
//
//  Created on 10/12/26.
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
import PIADesignSystem
import PIALibrary
import PIAUIKit
import UIKit

/// Paints the UIKit navigation bars around the SwiftUI screens. The colours follow the system appearance on
/// their own, so a bar never needs repainting when it changes.
@MainActor
enum NavigationBarStyle {

    /// The background of the plain bar.
    static let background = UIColor { $0.userInterfaceStyle == .dark ? .piaGrey6 : .piaGrey1 }

    /// The buttons and title of the plain bar.
    static let foreground = UIColor { $0.userInterfaceStyle == .dark ? .white : .piaGrey6 }

    /// Paints `navigationBar` with `tintColor`, `foreground` by default, over `barColors`: one colour is a
    /// solid background, two a gradient, and any other number the plain `background`.
    static func paint(_ navigationBar: UINavigationBar, tintColor: UIColor? = nil, barColors: [UIColor] = []) {
        UIView.animate(withDuration: 0.3, delay: 0, options: .allowUserInteraction) {
            navigationBar.tintColor = tintColor ?? foreground
            switch barColors.count {
            case 1:
                navigationBar.setBackgroundAppearenceColor(barColors.first)
                navigationBar.setBackgroundAppearenceImage(nil)
            case 2:
                var frame = navigationBar.bounds
                frame.size.height += navigationBar.frame.origin.y
                let gradient = CAGradientLayer(frame: frame, colors: barColors)
                navigationBar.setBackgroundAppearenceImage(gradient.createGradientImage(), colorAboveBar: barColors.first)
            default:
                navigationBar.setBackgroundAppearenceColor(background)
                navigationBar.setBackgroundAppearenceImage(nil)
            }
            navigationBar.setNeedsLayout()
        }
    }

    /// Shows `title` in the bar of `viewController`, which turns green while the VPN is connected.
    static func style(_ viewController: UIViewController, title: String) {
        let titleLabel = UILabel()
        titleLabel.text = title
        if Client.providers.vpnProvider.vpnStatus == .connected {
            titleLabel.font = .mediumFontWith(size: 16)
            titleLabel.textColor = .piaGrey6
            if let navigationBar = viewController.navigationController?.navigationBar {
                paint(navigationBar, tintColor: .piaGrey6, barColors: [.piaGreen, .piaGreenDark20])
            }
        } else {
            titleLabel.font = .regularFontWith(size: 14)
            titleLabel.textColor = foreground
            if let navigationBar = viewController.navigationController?.navigationBar {
                paint(navigationBar)
            }
        }
        titleLabel.sizeToFit()
        viewController.navigationItem.titleView = titleLabel
        viewController.setNeedsStatusBarAppearanceUpdate()
    }

    /// Shows the PIA logo in the plain bar of `viewController`, as the signup flow does.
    static func styleBranded(_ viewController: UIViewController) {
        viewController.navigationItem.titleView = NavigationLogoView(logo: Asset.navLogo.image)
        if let navigationBar = viewController.navigationController?.navigationBar {
            navigationBar.tintColor = foreground
            navigationBar.setBackgroundAppearenceColor(background)
        }
        viewController.setNeedsStatusBarAppearanceUpdate()
    }
}
