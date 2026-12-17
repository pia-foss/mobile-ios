//
//  DecoratorPurchaseProductsProvider.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 24/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

extension SubscriptionOption {
    func toPlan() -> Plan {
        switch self {
        case .monthly:
            return .monthly
        case .yearly:
            return .yearly
        }
    }
}

class DecoratorPurchaseProductsProvider: PurchaseProductsProviderType {
    private let accountProvider: AccountProvider
    private let errorMapper: PurchaseProductDomainErrorMapper
    private let store: InAppProvider

    init(accountProvider: AccountProvider, errorMapper: PurchaseProductDomainErrorMapper, store: InAppProvider) {
        self.accountProvider = accountProvider
        self.errorMapper = errorMapper
        self.store = store
    }

    @MainActor
    func purchase(subscriptionOption: SubscriptionOption) async -> Result<any InAppTransaction, PurchaseProductsError> {
        await accountProvider.purchase(plan: subscriptionOption.toPlan())
            .mapError { errorMapper.map(error: $0) }
    }
}
