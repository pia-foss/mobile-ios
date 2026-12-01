//
//  LatestNewsCardView.swift
//  PIALatestNews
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

struct LatestNewsCardView: View {
    private enum Metrics {
        static let artworkHorizontalInset: CGFloat = 60
        static let artworkTopInset: CGFloat = 80
        static let artworkBottomInset: CGFloat = 40
        static let borderWidth: CGFloat = 0.5
    }

    let card: LatestNews.Card
    let onClose: () -> Void
    let onCTA: () -> Void
    let onLearnMore: (URL) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            artwork
            content.layoutPriority(1)
        }
        .background(Color.pia.surfaceContainerPrimary)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.pia.outline, lineWidth: Metrics.borderWidth))
        .overlay(alignment: .topTrailing) {
            PIACloseButton(accessibilityLabel: L10n.Global.close, action: onClose)
                .padding(PIASpacing.s4)
                .accessibilityIdentifier(A11y.LatestNews.closeButton)
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: PIARadius.r12, style: .continuous)
    }

    private var artwork: some View {
        card.id.foreground.swiftUIImage
            .resizable()
            .scaledToFit()
            .padding(.horizontal, Metrics.artworkHorizontalInset)
            .padding(.top, Metrics.artworkTopInset)
            .padding(.bottom, Metrics.artworkBottomInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(card.id.background.swiftUIImage.resizable().scaledToFill())
            .clipped()
            .accessibilityHidden(true)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: PIASpacing.s8) {
            Text(card.title)
                .typography(.title2, color: .pia.onSurface)
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
            Text(card.description)
                .typography(.body2, color: .pia.onSurfaceContainerSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: PIASpacing.s16) {
                Button(action: onCTA) {
                    Text(card.ctaTitle)
                        .typography(.button1)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PIAButtonStyle(.primary, size: .compact))
                .accessibilityIdentifier(A11y.LatestNews.ctaButton)

                if let url = card.learnMoreURL {
                    Button {
                        onLearnMore(url)
                    } label: {
                        Text(L10n.Card.Wireguard.Cta.learn).typography(.button1)
                    }
                    .buttonStyle(PIAButtonStyle(.plain, size: .compact))
                    .fixedSize()
                    .accessibilityIdentifier(A11y.LatestNews.learnMoreButton)
                }
            }
            .padding(.top, PIASpacing.s8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PIASpacing.s20)
    }
}

extension LatestNews.Card.ID {
    fileprivate var background: ImageAsset {
        switch self {
        case .wireGuard: Asset.Cards.WireGuard.wgBackground
        }
    }

    fileprivate var foreground: ImageAsset {
        switch self {
        case .wireGuard: Asset.Cards.WireGuard.wgMain
        }
    }
}

#Preview {
    LatestNewsCardView(card: .wireGuard, onClose: {}, onCTA: {}, onLearnMore: { _ in })
        .frame(height: 640)
        .padding(PIASpacing.s20)
        .background(Color.pia.background)
}
