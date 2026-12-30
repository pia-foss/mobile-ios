//
//  ProductsProviderType.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 19/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary
import StoreKit

protocol ProductsProviderType {
    @MainActor
    func listPlanProducts() async -> Result<[Plan: any InAppProduct], StoreKitError>
}
