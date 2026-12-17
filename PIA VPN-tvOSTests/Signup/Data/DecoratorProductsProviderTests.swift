//
//  DecoratorProductsProviderTests.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 19/4/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import PIALibrary
import StoreKit
import XCTest

@testable import PIA_VPN_tvOS

@MainActor
final class DecoratorProductsProviderTests: XCTestCase {
    class Fixture {
        var accountProviderMock: AccountProviderMock!
        var storeSpy: InAppProviderSpy = InAppProviderSpy()
        var productConfigurationSpy = ProductConfigurationSpy()
    }

    var fixture: Fixture!
    var sut: DecoratorProductsProvider!

    func instantiateSut(
        listPlanProductsResult: Result<[Plan: any InAppProduct], StoreKitError>,
        appStoreInformation: AppStoreInformation?,
        subscriptionInformationError: Error?
    ) {
        fixture.accountProviderMock = AccountProviderMock(
            userResult: nil,
            errorResult: subscriptionInformationError,
            appStoreInformationResult: appStoreInformation)
        fixture.accountProviderMock.listPlanProductsResult = listPlanProductsResult
        sut = DecoratorProductsProvider(
            accountProvider: fixture.accountProviderMock,
            store: fixture.storeSpy,
            productConfiguration: fixture.productConfigurationSpy)
    }

    override func setUp() {
        fixture = Fixture()
    }

    override func tearDown() {
        fixture = nil
        sut = nil
    }

    func test_listPlanProducts_adds_nonLegacy_products_to_productConfiguration_when_there_is_valid_appstoreInformation() async {
        // GIVEN subscriptionInformation returns valid AppStoreInformation with legacy products
        let productsStub = PIAProduct.makeStubs()
        instantiateSut(
            listPlanProductsResult: .success(InAppProductMock.makeStubs()),
            appStoreInformation: AppStoreInformation(products: productsStub),
            subscriptionInformationError: nil)

        // WHEN listPlanProducts is executed
        _ = await sut.listPlanProducts()

        // THEN productConfigurationSpy captures the non legacy products
        XCTAssertEqual(fixture.productConfigurationSpy.setPlanCalledAttempt, 1)
        XCTAssertEqual(fixture.productConfigurationSpy.capturedProducts.count, 2)
        XCTAssertEqual(fixture.productConfigurationSpy.capturedProducts[.monthly], productsStub[0].identifier)
        XCTAssertEqual(fixture.productConfigurationSpy.capturedProducts[.yearly], productsStub[1].identifier)

        // AND startObservingTransactions method from storeSpy is called
        XCTAssertEqual(fixture.storeSpy.startObservingTransactionsCalledAttempt, 1)
    }

    func test_listPlanProducts_adds_default_products_to_productConfiguration_when_there_is_no_valid_appstoreInformation() async {
        // GIVEN subscriptionInformation throws
        instantiateSut(
            listPlanProductsResult: .success(InAppProductMock.makeStubs()),
            appStoreInformation: nil,
            subscriptionInformationError: NSError(domain: "any error", code: 0))

        // WHEN listPlanProducts is executed
        _ = await sut.listPlanProducts()

        // THEN productConfigurationSpy captures the default products
        XCTAssertEqual(fixture.productConfigurationSpy.setPlanCalledAttempt, 1)
        XCTAssertEqual(fixture.productConfigurationSpy.capturedProducts.count, 2)
        XCTAssertEqual(fixture.productConfigurationSpy.capturedProducts[.monthly], AppConstants.InApp.monthlyProductIdentifier)
        XCTAssertEqual(fixture.productConfigurationSpy.capturedProducts[.yearly], AppConstants.InApp.yearlyProductIdentifier)

        // AND startObservingTransactions method from storeSpy is called
        XCTAssertEqual(fixture.storeSpy.startObservingTransactionsCalledAttempt, 1)
    }

    func test_listPlanProducts_returns_the_account_provider_products() async throws {
        // GIVEN listPlanProducts returns valid products
        let productsStub = InAppProductMock.makeStubs()
        instantiateSut(
            listPlanProductsResult: .success(productsStub),
            appStoreInformation: nil,
            subscriptionInformationError: NSError(domain: "any error", code: 0))

        // WHEN listPlanProducts is executed
        let products = try await sut.listPlanProducts().get()

        // THEN it returns the provided products
        XCTAssertEqual(products.count, productsStub.count)
        XCTAssertEqual(products[.monthly]?.identifier, productsStub[.monthly]?.identifier)
        XCTAssertEqual(products[.monthly]?.native as? InAppProductMock.Native, productsStub[.monthly]?.native)
        XCTAssertEqual(products[.yearly]?.identifier, productsStub[.yearly]?.identifier)
        XCTAssertEqual(products[.yearly]?.native as? InAppProductMock.Native, productsStub[.yearly]?.native)
    }

    func test_listPlanProducts_fails_when_the_account_provider_fails() async {
        // GIVEN listPlanProducts fails
        instantiateSut(
            listPlanProductsResult: .failure(.networkError(URLError(.notConnectedToInternet))),
            appStoreInformation: nil,
            subscriptionInformationError: nil)

        // WHEN listPlanProducts is executed
        let result = await sut.listPlanProducts()

        // THEN it fails
        guard case .failure(.networkError) = result else {
            return XCTFail("Expected a network error, got \(result)")
        }
    }
}
