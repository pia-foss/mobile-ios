//
//  RestorePurchasesTests.swift
//  PIALibraryTests
//
//  Copyright © 2026 Private Internet Access, Inc.
//
//  This file is part of the Private Internet Access iOS Client.
//
//  The Private Internet Access iOS Client is free software: you can redistribute it and/or
//  modify it under the terms of the GNU General Public License as published by the Free
//  Software Foundation, either version 3 of the License, or (at your option) any later version.
//
//  The Private Internet Access iOS Client is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
//  or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more
//  details.
//
//  You should have received a copy of the GNU General Public License along with the Private
//  Internet Access iOS Client.  If not, see <https://www.gnu.org/licenses/>.
//

import PIABase
import StoreKit
import XCTest

@testable import PIALibrary

/// `restorePurchases()` reads the store through the global `Client.store`, so these are XCTest
/// cases, which run one at a time, and the store is put back after each.
final class RestorePurchasesTests: XCTestCase {
    private var originalStore: (any InAppProvider)!
    private var store: StoreSpy!
    private var sut: DefaultAccountProvider!

    override func setUp() {
        super.setUp()
        originalStore = Client.store
        store = StoreSpy()
        Client.store = store
        sut = AccountFactory.makeDefaultAccountProvider()
    }

    override func tearDown() {
        Client.store = originalStore
        sut = nil
        store = nil
        super.tearDown()
    }

    func test_restore_withReceiptOnDevice_returnsItWithoutSyncing() async throws {
        // GIVEN a subscription already on the device
        let receipt = JWS("receipt-on-device")!
        store.receipt = receipt

        // WHEN restoring
        let result = await sut.restorePurchases()

        // THEN it is returned without asking the App Store, so no Apple ID prompt is shown
        XCTAssertEqual(try result.get().value, receipt.value)
        XCTAssertEqual(store.syncCount, 0)
    }

    func test_restore_withoutReceiptOnDevice_returnsTheSyncedReceipt() async throws {
        // GIVEN no subscription on the device, and one the App Store sync brings down
        let receipt = JWS("synced-receipt")!
        let store = self.store!
        store.onSync = { [weak store] in
            store?.receipt = receipt
            return nil
        }

        // WHEN restoring
        let result = await sut.restorePurchases()

        // THEN it syncs once and returns the synced subscription
        XCTAssertEqual(try result.get().value, receipt.value)
        XCTAssertEqual(store.syncCount, 1)
    }

    func test_restore_withoutReceiptOnDevice_whenSyncIsCancelled_failsWithNoReceipt() async {
        // GIVEN no subscription on the device, and the customer cancels the Apple ID prompt
        store.onSync = { StoreKitError.userCancelled }

        // WHEN restoring
        let result = await sut.restorePurchases()

        // THEN nothing is restored, so the customer is not signed in
        XCTAssertEqual(store.syncCount, 1)
        guard case .failure(let error) = result else {
            return XCTFail("Expected restore to fail, got \(result)")
        }
        XCTAssertEqual(error, .noReceipt)
    }
}

/// An App Store stand-in that serves a configurable receipt and counts syncs.
private final class StoreSpy: InAppProvider {
    var receipt: JWS?
    var onSync: () -> Error? = { nil }
    private(set) var syncCount = 0

    var availableProducts: [any InAppProduct]?

    func currentSubscriptionReceipt() async -> SubscriptionReceipt? {
        receipt.map { SubscriptionReceipt(jws: $0, expiration: nil) }
    }

    func synchronizeEntitlements() async -> Error? {
        syncCount += 1
        return onSync()
    }

    // MARK: Unused by restore

    func startObservingTransactions() {}

    func stopObservingTransactions() {}

    func fetchProducts(identifiers: Set<String>) async -> Result<[any InAppProduct], StoreKitError> {
        .success([])
    }

    func purchase(product: any InAppProduct) async -> Result<any InAppTransaction, ClientError> {
        .failure(.productUnavailable)
    }

    func purchase(
        product: any InAppProduct,
        promotionalOffer signature: InAppPromotionalOfferSignature,
        appAccountToken: UUID
    ) async -> Result<any InAppTransaction, ClientError> {
        .failure(.productUnavailable)
    }

    func eligibleDaysForIntroOffer(for product: any InAppProduct) async -> Int { 0 }

    func finishTransaction(_ transaction: any InAppTransaction, success: Bool) {}

    func promotionalOffers(for product: any InAppProduct) async -> [InAppPromotionalOffer] { [] }
}
