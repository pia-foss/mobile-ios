//
//  PurchaseProductUseCase.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 8/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

protocol PurchaseProductUseCaseType {
    @MainActor
    func callAsFunction(subscriptionOption: SubscriptionOption) async throws -> InAppTransaction
}

class PurchaseProductUseCase: PurchaseProductUseCaseType {
    private let purchaseProductsProvider: PurchaseProductsProviderType

    init(purchaseProductsProvider: PurchaseProductsProviderType) {
        self.purchaseProductsProvider = purchaseProductsProvider
    }

    /// - Throws: `PurchaseProductsError`.
    @MainActor
    func callAsFunction(subscriptionOption: SubscriptionOption) async throws -> InAppTransaction {
        try await purchaseProductsProvider.purchase(subscriptionOption: subscriptionOption).get()
    }
}
