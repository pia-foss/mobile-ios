//
//  PromoOfferBannerData.swift
//  PIADashboard
//
//  Copyright © 2026 Private Internet Access, Inc.
//

import Foundation

/// The promotional offer the banner and the details sheet describe.
public struct PromoOfferBannerData: Equatable, Sendable {
    /// Approximate length in days. 1 month is always 30 days.
    public let freeDays: Int
    /// When current access ends, and so the day the free days start.
    public let expiryDate: Date
    /// `expiryDate` plus the offer's calendar length.
    public let renewalDate: Date
    /// Already localized, e.g. "$11.95/month". `nil` when the App Store returned no price.
    public let renewalPrice: String?
    public let productIdentifier: String
    public let offerIdentifier: String

    public init(
        freeDays: Int,
        expiryDate: Date,
        renewalDate: Date,
        renewalPrice: String?,
        productIdentifier: String,
        offerIdentifier: String
    ) {
        self.freeDays = freeDays
        self.expiryDate = expiryDate
        self.renewalDate = renewalDate
        self.renewalPrice = renewalPrice
        self.productIdentifier = productIdentifier
        self.offerIdentifier = offerIdentifier
    }
}

#if DEBUG
    extension PromoOfferBannerData {
        public static var preview: Self {
            .init(
                freeDays: 60,
                expiryDate: Date(timeIntervalSince1970: 1_760_313_600),
                renewalDate: Date(timeIntervalSince1970: 1_765_497_600),
                renewalPrice: "$11.95/month",
                productIdentifier: "com.privateinternetaccess.subscription.1month",
                offerIdentifier: "autobilloff60d"
            )
        }
    }
#endif
