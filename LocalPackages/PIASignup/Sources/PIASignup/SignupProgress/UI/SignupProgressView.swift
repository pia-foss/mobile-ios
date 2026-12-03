//
//  SignupProgressView.swift
//  PIASignup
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

import PIAAccessibility
import PIAAssetsMobile
import PIADesignSystem
import PIALocalizations
import PIASwiftUI
import SwiftUI

/// Creates the account as soon as it appears, then hands it to the host, or explains why it
/// couldn't.
public struct SignupProgressView: View {
    private enum Metrics {
        /// The gap the UIKit screen had between the spinner and the title.
        static let titleSpacing: CGFloat = 50
        static let messageSpacing: CGFloat = 10

        /// Keeps the column readable on iPad, Mac Catalyst and the unfolded iPhone Duo.
        static let maxContentWidth: CGFloat = 480
    }

    @StateObject private var store: SignupProgressStore

    public init(
        initialState: SignupProgress.State = SignupProgress.State(),
        dependencies: SignupProgress.Dependencies
    ) {
        _store = StateObject(
            wrappedValue: SignupProgressStore(initialState: initialState, dependencies: dependencies)
        )
    }

    public var body: some View {
        GeometryReader { geometry in
            ScrollView {
                content
                    .padding(PIASpacing.s20)
                    .frame(maxWidth: Metrics.maxContentWidth)
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
        }
        .background(Color.pia.background.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11y.SignupProgress.screen)
        .onAppear {
            store.send(.onAppear)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch store.state.phase {
        case .idle, .creating:
            creating

        case .failed:
            PIAStatusMessageView(
                image: Asset.imageAccountFailed.swiftUIImage,
                title: L10n.Signup.Failure.title,
                message: L10n.Signup.Failure.message,
                buttonTitle: L10n.Signup.Failure.submit.uppercased(),
                buttonAccessibilityIdentifier: A11y.SignupProgress.close
            ) {
                store.send(.closeTapped)
            }

        case .unreachable:
            PIAStatusMessageView(
                image: Asset.imageNoInternet.swiftUIImage,
                title: L10n.Signup.Unreachable.title,
                message: L10n.Signup.Unreachable.message,
                buttonTitle: L10n.Signup.Unreachable.submit.uppercased(),
                buttonAccessibilityIdentifier: A11y.SignupProgress.retry
            ) {
                store.send(.retryTapped)
            }
        }
    }

    private var creating: some View {
        VStack(spacing: 0) {
            PIACircleProgressView()

            Text(L10n.Signup.InProgress.title)
                .typography(.title2, color: .pia.onBackground)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, Metrics.titleSpacing)

            Text(L10n.Signup.InProgress.message)
                .typography(.body2, color: .pia.onSurfaceContainerPrimary)
                .multilineTextAlignment(.center)
                .padding(.top, Metrics.messageSpacing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(A11y.SignupProgress.progress)
    }
}

private extension SignupProgress.Dependencies {
    static var preview: Self {
        .init(signup: { .failure(.unreachable) }, emit: { _ in })
    }
}

#Preview("Creating") {
    SignupProgressView(initialState: .init(phase: .creating), dependencies: .preview)
}

#Preview("Failed") {
    SignupProgressView(initialState: .init(phase: .failed), dependencies: .preview)
}

#Preview("Unreachable") {
    SignupProgressView(initialState: .init(phase: .unreachable), dependencies: .preview)
}
