//
//  PIAStatusMessageView.swift
//  PIASwiftUI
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

import PIADesignSystem
import SwiftUI

/// An illustration, a title, a message and one primary button: the shape of a full-screen status
/// (an error, an empty state, a permission prompt).
///
/// Only the content column; the host decides the background and scrolling. `PIASwiftUI` ships no
/// assets, so the host passes the illustration.
public struct PIAStatusMessageView: View {
    private enum Metrics {
        static let imageHeight: CGFloat = 120
        static let titleSpacing: CGFloat = 20
        static let messageSpacing: CGFloat = 10
        static let buttonSpacing: CGFloat = 40
    }

    private let image: Image
    private let title: String
    private let message: String
    private let buttonTitle: String
    private let buttonAccessibilityIdentifier: String?
    private let action: () -> Void

    public init(
        image: Image,
        title: String,
        message: String,
        buttonTitle: String,
        buttonAccessibilityIdentifier: String? = nil,
        action: @escaping () -> Void
    ) {
        self.image = image
        self.title = title
        self.message = message
        self.buttonTitle = buttonTitle
        self.buttonAccessibilityIdentifier = buttonAccessibilityIdentifier
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 0) {
            image
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: Metrics.imageHeight)
                .accessibilityHidden(true)

            Text(title)
                .typography(.title2, color: .pia.onBackground)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, Metrics.titleSpacing)

            Text(message)
                .typography(.body2, color: .pia.onSurfaceContainerPrimary)
                .multilineTextAlignment(.center)
                .padding(.top, Metrics.messageSpacing)

            Button(action: action) {
                Text(buttonTitle).typography(.button1)
            }
            .buttonStyle(PIAButtonStyle(.primary))
            .accessibilityIdentifier(buttonAccessibilityIdentifier ?? "")
            .padding(.top, Metrics.buttonSpacing)
        }
    }
}

#Preview {
    PIAStatusMessageView(
        image: Image(systemName: "wifi.slash"),
        title: "No internet",
        message: "Check your connection and try again.",
        buttonTitle: "TRY AGAIN"
    ) {}
    .padding(PIASpacing.s20)
    .background(Color.pia.background)
}
