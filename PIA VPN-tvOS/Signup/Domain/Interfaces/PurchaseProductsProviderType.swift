//
//  PurchaseProductsProviderType.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 24/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

protocol PurchaseProductsProviderType {
    @MainActor
    func purchase(subscriptionOption: SubscriptionOption) async -> Result<any InAppTransaction, PurchaseProductsError>
}
