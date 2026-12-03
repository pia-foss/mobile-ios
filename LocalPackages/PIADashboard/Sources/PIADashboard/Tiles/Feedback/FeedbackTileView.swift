//
//  FeedbackTileView.swift
//  PIADashboard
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

#if os(iOS)
    import PIAAccessibility
    import PIAAssetsMobile
    import PIADesignSystem
    import PIALocalizations
    import SwiftUI

    /// The fixed tile that asks how the app is doing, with thumbs up, thumbs down and close.
    ///
    /// It has no state of its own, so it is a plain view: the host decides what each button does (rate,
    /// send feedback, dismiss) and whether the tile is shown at all.
    public struct FeedbackTileView: View {
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass

        private let onPositiveRating: () -> Void
        private let onNegativeRating: () -> Void
        private let onDismiss: () -> Void

        private enum Metrics {
            static let imageSize = CGSize(width: 90, height: 100)
            static let rateButtonSize: CGFloat = 56
            static let closeIconSize: CGFloat = 10
        }

        public init(
            onPositiveRating: @escaping () -> Void,
            onNegativeRating: @escaping () -> Void,
            onDismiss: @escaping () -> Void
        ) {
            self.onPositiveRating = onPositiveRating
            self.onNegativeRating = onNegativeRating
            self.onDismiss = onDismiss
        }

        public var body: some View {
            HStack(spacing: PIASpacing.s16) {
                if horizontalSizeClass == .regular {
                    Spacer()
                }

                Image(decorative: Asset.imageAccessCard)
                    .resizable()
                    .scaledToFit()
                    .frame(width: Metrics.imageSize.width, height: Metrics.imageSize.height)

                if horizontalSizeClass != .regular {
                    Spacer()
                }

                VStack(spacing: PIASpacing.s12) {
                    Text(L10n.Tiles.Feedback.title)
                        .typography(.subtitle1, color: .pia.onSurface)

                    HStack(spacing: PIASpacing.s12) {
                        rateButton(Asset.iconThumbsDown, action: onNegativeRating)
                            .accessibilityIdentifier(A11y.Tiles.feedbackNegative)

                        rateButton(Asset.iconThumbsUp, action: onPositiveRating)
                            .accessibilityIdentifier(A11y.Tiles.feedbackPositive)
                    }
                }

                Spacer()
            }
            .overlay(alignment: .topTrailing) { dismissButton }
            .padding(.vertical, PIASpacing.s8)
            .padding(.horizontal, PIASpacing.s16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.pia.surfaceContainerSecondary)
        }

        @ViewBuilder
        private func rateButton(_ icon: ImageAsset, action: @escaping () -> Void) -> some View {
            Button(action: action) {
                Image(asset: icon)
                    .foregroundColor(.pia.onSurface)
                    .frame(width: Metrics.rateButtonSize, height: Metrics.rateButtonSize)
                    .background(Color.pia.surfaceContainerPrimary)
                    .clipShape(Circle())
                    .piaShadow()
            }
            .buttonStyle(.plain)
        }

        @ViewBuilder
        private var dismissButton: some View {
            Button(action: onDismiss) {
                Image(decorative: Asset.iconClose)
                    .resizable()
                    .scaledToFit()
                    .frame(width: Metrics.closeIconSize, height: Metrics.closeIconSize)
                    .padding(PIASpacing.s8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Global.close)
            .accessibilityIdentifier(A11y.Tiles.feedbackDismiss)
        }
    }

    #if DEBUG
        private struct FeedbackTilePreview: View {
            var body: some View {
                TileContainer(tile: .feedback) {
                    FeedbackTileView(onPositiveRating: {}, onNegativeRating: {}, onDismiss: {})
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color.pia.background)
            }
        }

        #Preview("Light") {
            FeedbackTilePreview()
        }

        #Preview("Dark") {
            FeedbackTilePreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
