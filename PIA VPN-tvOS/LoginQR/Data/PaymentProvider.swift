//
//  PaymentProvider.swift
//  PIA VPN-tvOS
//
//  Created by Said Rehouni on 20/5/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIABase
import PIALibrary

final class PaymentProvider: PaymentProviderType {
    private let store: InAppProvider

    init(store: InAppProvider) {
        self.store = store
    }

    func refreshPaymentReceipt() async throws -> JWS {
        if let error = await store.synchronizeEntitlements() {
            throw error
        }

        guard let jws = await store.currentSubscriptionReceipt()?.jws else {
            throw ClientError.unexpectedReply
        }

        return jws
    }
}
