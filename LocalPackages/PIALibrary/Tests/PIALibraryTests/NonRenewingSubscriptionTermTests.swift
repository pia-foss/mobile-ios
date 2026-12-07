//
//  NonRenewingSubscriptionTermTests.swift
//  PIALibraryTests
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
import Testing

@testable import PIALibrary

@Suite("NonRenewingSubscriptionTerm")
struct NonRenewingSubscriptionTermTests {

    private static let monthly = AppConstants.LegacyInApp.monthlyProductIdentifier
    private static let yearly = AppConstants.LegacyInApp.yearlyProductIdentifier

    /// 2026-06-29 09:42:38 UTC, the purchase date of the receipt that locked a tester out.
    private let purchaseDate = Date(timeIntervalSince1970: 1_782_726_158)

    private func date(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }

    @Test("A monthly purchase runs for one calendar month")
    func monthlyTerm() {
        let expiration = NonRenewingSubscriptionTerm.expiration(productID: Self.monthly, purchaseDate: purchaseDate)
        #expect(expiration == date("2026-07-29T09:42:38Z"))
    }

    @Test("A yearly purchase runs for one calendar year")
    func yearlyTerm() {
        let expiration = NonRenewingSubscriptionTerm.expiration(productID: Self.yearly, purchaseDate: purchaseDate)
        #expect(expiration == date("2027-06-29T09:42:38Z"))
    }

    @Test("A monthly purchase on the 31st ends on the last day of a shorter month")
    func monthlyTermRollsBackToEndOfMonth() {
        let purchaseDate = date("2027-01-31T12:00:00Z")
        let expiration = NonRenewingSubscriptionTerm.expiration(productID: Self.monthly, purchaseDate: purchaseDate)
        #expect(expiration == date("2027-02-28T12:00:00Z"))
    }

    @Test(
        "Every legacy non-renewing product has a term",
        arguments: [
            AppConstants.LegacyInApp.monthlyProductIdentifier,
            AppConstants.LegacyInApp.yearlyProductIdentifier,
            AppConstants.LegacyInApp.oldMonthlyProductIdentifier,
            AppConstants.LegacyInApp.oldYearlyProductIdentifier
        ])
    func legacyProductsHaveTerms(productID: String) {
        #expect(NonRenewingSubscriptionTerm.expiration(productID: productID, purchaseDate: purchaseDate) != nil)
    }

    @Test("A purchase is active within its term")
    func activeWithinTerm() {
        // GIVEN a monthly purchase, two weeks in
        let now = date("2026-07-13T00:00:00Z")

        // THEN it still grants access
        #expect(NonRenewingSubscriptionTerm.isActive(productID: Self.monthly, purchaseDate: purchaseDate, now: now))
    }

    @Test("A purchase past its term is not active")
    func expiredAfterTerm() {
        // GIVEN the monthly purchase from the bug report, checked months later
        let now = date("2026-12-07T07:55:22Z")

        // THEN it no longer counts as a subscription
        #expect(!NonRenewingSubscriptionTerm.isActive(productID: Self.monthly, purchaseDate: purchaseDate, now: now))
    }

    @Test("A purchase is still active a second before the end of its term")
    func activeJustBeforeEndOfTerm() {
        let justBefore = date("2026-07-29T09:42:37Z")
        #expect(NonRenewingSubscriptionTerm.isActive(productID: Self.monthly, purchaseDate: purchaseDate, now: justBefore))
    }

    @Test("A purchase stops being active exactly at the end of its term")
    func expiredAtEndOfTerm() {
        let end = date("2026-07-29T09:42:38Z")
        #expect(!NonRenewingSubscriptionTerm.isActive(productID: Self.monthly, purchaseDate: purchaseDate, now: end))
    }

    @Test("A product with an unknown term is never active")
    func unknownProductIsInactive() {
        // GIVEN a non-renewing product PIA never configured a term for, bought a moment ago
        let productID = "com.privateinternetaccess.unknown"

        // THEN it has no term and does not count as a subscription
        #expect(NonRenewingSubscriptionTerm.expiration(productID: productID, purchaseDate: purchaseDate) == nil)
        #expect(!NonRenewingSubscriptionTerm.isActive(productID: productID, purchaseDate: purchaseDate, now: purchaseDate))
    }
}
