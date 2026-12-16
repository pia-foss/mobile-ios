//
//  DecoratorProductsProvider.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 19/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary
import StoreKit

final class DecoratorProductsProvider: ProductsProviderType {
    private let accountProvider: AccountProvider
    private let store: InAppProvider
    private let productConfiguration: ProductConfigurationType

    init(accountProvider: AccountProvider, store: InAppProvider, productConfiguration: ProductConfigurationType) {
        self.accountProvider = accountProvider
        self.store = store
        self.productConfiguration = productConfiguration
    }

    @MainActor
    func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError> {
        await setupProducts()
        return await accountProvider.listPlanProducts()
    }

    @MainActor
    private func setupProducts() async {
        do {
            if let info = try await accountProvider.subscriptionInformation() {
                var plans: [String: Plan] = [:]
                for product in info.products where !product.legacy {
                    plans[product.identifier] = product.plan
                }
                productConfiguration.setPlans(plans)
            }
        } catch {
            productConfiguration.setDefaultPlanProducts()
        }

        store.startObservingTransactions()
    }
}
