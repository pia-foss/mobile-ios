//
//  AccountInformationVerifier.swift
//  PIA VPN
//
//  Created by Laura S on 4/25/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

protocol AccountInformationAvailabilityVerifierType {
    typealias Completion = (() -> Void)?
    @MainActor
    func verifyAccountInformationAvailabity(after deadline: TimeInterval?, completion: Completion)
    @MainActor
    func verifyAccountInformationAvailabity(after deadline: TimeInterval?) async

}

class AccountInformationAvailabilityVerifier:
    AccountInformationAvailabilityVerifierType
{

    private let accountProvider: AccountProvider
    private let notificationCenter: NotificationCenterType
    private let userDefaults: UserDefaultsType

    internal static let defaultDeadlineInSeconds: TimeInterval = 43200
    static let kAccountInfoAvailabilityDate = "kAccountInfoAvailabilityDate"

    init(accountProvider: AccountProvider, notificationCenter: NotificationCenterType, userDefaults: UserDefaultsType) {
        self.accountProvider = accountProvider
        self.notificationCenter = notificationCenter
        self.userDefaults = userDefaults
    }

    private func shouldVerify(after deadline: TimeInterval) -> Bool {

        guard let previouslyVerified = userDefaults.date(forKey: Self.kAccountInfoAvailabilityDate),
            let verifiedSecondsAgo = previouslyVerified.timeIntervalSince1970.timeUntilNow()
        else { return true }

        return verifiedSecondsAgo >= deadline

    }

    @MainActor
    func verifyAccountInformationAvailabity(after deadline: TimeInterval?, completion: Completion) {
        Task { @MainActor in
            await verifyAccountInformationAvailabity(after: deadline)
            completion?()
        }
    }

    @MainActor
    func verifyAccountInformationAvailabity(after deadline: TimeInterval?) async {
        if let deadline, !shouldVerify(after: deadline) {
            return
        }
        await verify()
    }

}

extension AccountInformationAvailabilityVerifier {
    @MainActor
    private func verify() async {
        do throws(ClientError) {
            _ = try await accountProvider.accountInformation()
        } catch {
            if error == .unauthorized {
                notificationCenter.post(name: .PIAUnauthorized, object: nil)
                return
            }
        }
        userDefaults.set(date: Date(), forKey: Self.kAccountInfoAvailabilityDate)
    }
}
