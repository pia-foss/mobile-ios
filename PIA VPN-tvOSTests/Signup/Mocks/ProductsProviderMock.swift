//
//  ProductsProviderMock.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 19/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary
import StoreKit

@testable import PIA_VPN_tvOS

class ProductsProviderMock: ProductsProviderType {
    private let result: Result<[Plan: any InAppProduct], StoreKitError>

    init(result: Result<[Plan: any InAppProduct], StoreKitError>) {
        self.result = result
    }

    /// No products is a failure, as `DefaultAccountProvider` reports it.
    convenience init(result: ([Plan: any InAppProduct]?, Error?)) {
        self.init(result: result.0.map { .success($0) } ?? .failure(.unknown))
    }

    func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError> {
        result
    }
}
