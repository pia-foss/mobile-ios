//
//  SettingsDelegate.swift
//  PIA VPN
//
//  Created by Jose Blaya on 15/6/21.
//  Copyright © 2021 Private Internet Access, Inc.
//
//  This file is part of the Private Internet Access iOS Client.
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software
//  without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
//  permit persons to whom the Software is furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A
//  PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF
//  CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

//

import Foundation
import PIALibrary

@MainActor
protocol SettingsDelegate: AnyObject {
    func savePreferences()
    func resetProtocolSettings()
    func updateSocketType(socketType: String?)
    func updateRemotePort(port: UInt16)
    func updateDataEncryption(encryption value: String)
    func updateDNS(key: String)
}

extension Notification.Name {
    /// Settings edited `pendingPreferences`, which are only committed when Settings closes.
    /// Kept apart from `.PIASettingsHaveChanged` so the rest of the app only reacts to committed changes.
    static let PIAPendingSettingsHaveChanged = Notification.Name("PIAPendingSettingsHaveChanged")
}
