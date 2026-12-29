//
//  DecoratorPurchaseProductsProviderTests.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 28/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import PIALibrary
import XCTest

@testable import PIA_VPN_tvOS

@MainActor
final class DecoratorPurchaseProductsProviderTests: XCTestCase {
    class Fixture {
        var storeSpy: InAppProviderSpy = InAppProviderSpy()
        var accountProviderMock = AccountProviderMock(userResult: nil, errorResult: nil)
    }

    var fixture: Fixture!
    var sut: DecoratorPurchaseProductsProvider!

    func instantiateSut(purchaseResult: Result<any InAppTransaction, ClientError>) {
        fixture.accountProviderMock.purchaseResult = purchaseResult
        sut = DecoratorPurchaseProductsProvider(
            accountProvider: fixture.accountProviderMock,
            errorMapper: PurchaseProductDomainErrorMapper(),
            store: fixture.storeSpy)
    }

    override func setUp() {
        fixture = Fixture()
    }

    override func tearDown() {
        fixture = nil
        sut = nil
    }

    func test_purchase_succeeds_when_the_account_provider_returns_a_transaction() async throws {
        // GIVEN the account provider purchases successfully
        let transactionStub = InAppTransactionMock.makeStub()
        instantiateSut(purchaseResult: .success(transactionStub))

        // WHEN purchase is executed
        let transaction = try await sut.purchase(subscriptionOption: .yearly).get()

        // THEN it returns the transaction for the matching plan
        XCTAssertEqual(transaction.identifier, transactionStub.identifier)
        XCTAssertEqual(transaction.description, transactionStub.description)
        XCTAssertEqual(fixture.accountProviderMock.purchasedPlans, [.yearly])
    }

    func test_purchase_fails_with_productNotFound_when_the_product_is_unavailable() async {
        // GIVEN the account provider has no product for the plan
        instantiateSut(purchaseResult: .failure(.productUnavailable))

        // WHEN purchase is executed
        let result = await sut.purchase(subscriptionOption: .monthly)

        // THEN it fails with productNotFound
        guard case .failure(let error) = result else {
            return XCTFail("Expected failure, got success")
        }
        XCTAssertEqual(error, .productNotFound)
    }

    func test_purchase_fails_with_generic_error_when_the_account_provider_fails() async {
        // GIVEN the account provider fails
        instantiateSut(purchaseResult: .failure(.unexpectedReply))

        // WHEN purchase is executed
        let result = await sut.purchase(subscriptionOption: .monthly)

        // THEN it fails with a generic error
        guard case .failure(let error) = result else {
            return XCTFail("Expected failure, got success")
        }
        XCTAssertEqual(error, .generic)
    }
}

extension DecoratorPurchaseProductsProviderTests {
    func test_purchase_fails_with_paymentCancelled_when_the_user_cancels() async {
        // GIVEN the user cancels the App Store purchase
        instantiateSut(purchaseResult: .failure(.userCancelled))

        // WHEN purchase is executed
        let result = await sut.purchase(subscriptionOption: .monthly)

        // THEN it fails with paymentCancelled
        guard case .failure(let error) = result else {
            return XCTFail("Expected failure, got success")
        }
        XCTAssertEqual(error, .paymentCancelled)
    }
}
