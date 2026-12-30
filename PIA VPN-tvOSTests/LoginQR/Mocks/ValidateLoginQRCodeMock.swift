//
//  ValidateLoginQRCodeMock.swift
//  PIA VPN-tvOSTests
//
//  Created by Said Rehouni on 12/3/24.
//  Copyright © 2024 Private Internet Access Inc. All rights reserved.
//

import Foundation
import PIALibrary

@testable import PIA_VPN_tvOS

class ValidateLoginQRCodeMock: ValidateLoginQRCodeUseCaseType {
    private let error: ClientError?
    private let suspendsUntilCancelled: Bool
    var onCancelled: (() -> Void)?

    init(error: ClientError?, suspendsUntilCancelled: Bool = false) {
        self.error = error
        self.suspendsUntilCancelled = suspendsUntilCancelled
    }

    func callAsFunction(qrCodeToken: LoginQRCode) async throws {
        if suspendsUntilCancelled {
            do {
                try await Task.sleep(nanoseconds: 60_000_000_000)
            } catch {
                onCancelled?()
                throw error
            }
        }
        guard let error = error else { return }
        throw error
    }
}
