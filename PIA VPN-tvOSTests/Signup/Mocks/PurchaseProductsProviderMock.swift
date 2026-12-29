//
//  PurchaseProductsProviderMock.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 28/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

@testable import PIA_VPN_tvOS

class PurchaseProductsProviderMock: PurchaseProductsProviderType {
    private let result: Result<any InAppTransaction, PurchaseProductsError>

    init(result: Result<any InAppTransaction, PurchaseProductsError>) {
        self.result = result
    }

    func purchase(subscriptionOption: SubscriptionOption) async -> Result<any InAppTransaction, PurchaseProductsError> {
        result
    }
}
