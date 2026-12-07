//
//  NonRenewingSubscriptionTerm.swift
//  PIALibrary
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

import Foundation

/// How long one of the legacy non-renewing subscriptions lasts.
///
/// StoreKit keeps returning a non-renewing subscription from `Transaction.currentEntitlements`
/// forever, with no `expirationDate`: Apple leaves the expiry to the app. Without one, a purchase
/// that ran out years ago reads as a live subscription, so the paywall refuses to sell a new one
/// and offers a restore the backend then rejects.
enum NonRenewingSubscriptionTerm {

    /// The term of each non-renewing product PIA has sold. None is sold any more.
    private static let terms: [String: DateComponents] = [
        AppConstants.LegacyInApp.monthlyProductIdentifier: DateComponents(month: 1),
        AppConstants.LegacyInApp.yearlyProductIdentifier: DateComponents(year: 1),
        AppConstants.LegacyInApp.oldMonthlyProductIdentifier: DateComponents(month: 1),
        AppConstants.LegacyInApp.oldYearlyProductIdentifier: DateComponents(year: 1)
    ]

    /// When a non-renewing purchase stops granting access.
    ///
    /// - Parameters:
    ///   - productID: The purchased product.
    ///   - purchaseDate: When it was bought.
    /// - Returns: The end of its term, or `nil` for a product whose term is unknown.
    static func expiration(productID: String, purchaseDate: Date) -> Date? {
        guard let term = terms[productID] else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(byAdding: term, to: purchaseDate)
    }

    /// Whether a non-renewing purchase still grants access at `now`.
    ///
    /// A product whose term is unknown is treated as expired: it cannot be shown to be live, and
    /// treating it as live is what locks the customer out of buying.
    static func isActive(productID: String, purchaseDate: Date, now: Date) -> Bool {
        guard let expiration = expiration(productID: productID, purchaseDate: purchaseDate) else {
            return false
        }
        return expiration > now
    }
}
