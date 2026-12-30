//
//  GetAvailableProductsUseCase.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 7/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation

protocol GetAvailableProductsUseCaseType {
    @MainActor
    func getAllProducts() async throws -> [SubscriptionProduct]
    @MainActor
    func getProduct(productId: String) async throws -> SubscriptionProduct?
}

class GetAvailableProductsUseCase: GetAvailableProductsUseCaseType {
    private let productsProvider: ProductsProviderType

    init(productsProvider: ProductsProviderType) {
        self.productsProvider = productsProvider
    }

    @MainActor
    func getAllProducts() async throws -> [SubscriptionProduct] {
        guard case .success(let products) = await productsProvider.listPlanProducts() else {
            throw SubscriptionProductsError.generic
        }

        var subscriptionProducts = [SubscriptionProduct]()
        products.forEach { product in
            switch product.key {
            case .monthly:
                subscriptionProducts.append(SubscriptionProduct(product: product.value, type: .monthly))
            case .yearly:
                subscriptionProducts.append(SubscriptionProduct(product: product.value, type: .yearly))
            default:
                break
            }
        }
        guard !subscriptionProducts.isEmpty else {
            throw SubscriptionProductsError.noProducts
        }
        return subscriptionProducts
    }

    @MainActor
    func getProduct(productId: String) async throws -> SubscriptionProduct? {
        let products = try await getAllProducts()
        return products.first { $0.product.identifier == productId }
    }
}
