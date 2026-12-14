//
//  DashboardRouting.swift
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

import UIKit

/// What the side menu, home screen shortcuts and in-app messages open from the dashboard
/// (`DashboardCoordinator`).
@MainActor
protocol DashboardRouting: AnyObject {
    /// What flows started from outside the dashboard present from, such as the tvOS QR login.
    var presenter: UIViewController { get }
    func selectRegion(animated: Bool)
    func openSettings()
    func openAccount()
    func openDedicatedIp()
    func openAbout()
    /// Locks the screen behind a spinner, as the PlatformSDK upgrade does while a Dedicated IP waits for
    /// the server list.
    func showLoadingAnimation()
    func hideLoadingAnimation()
    /// Closes whatever is presented over the dashboard, as home screen shortcuts do before connecting.
    func dismissPresented()
}
