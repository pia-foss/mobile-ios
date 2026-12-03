//
//  AvailableTiles.swift
//  PIA VPN
//
//  Created by Diego Trevisan on 25/11/2019.
//  Copyright © 2020 Private Internet Access, Inc.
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

import PIAAssetsMobile
import PIADesignSystem
import PIALibrary
import PIALocalizations
import SwiftUI

/// Deprecated: replaced by `FeedbackTileView` in PIADashboard (`Tiles/Feedback/FeedbackTileView.swift`), which
/// `DashboardView` shows as its fixed tile. Kept only while `DashboardViewController` is the dashboard;
/// delete it with `FeedbackTile` when the SwiftUI dashboard replaces it.
struct FeedbackTileView: View {
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private let ratingManager: RatingManagerProtocol = RatingManager.shared

    private var cardBackgroungColor: UIColor {
        colorScheme == .dark ? .piaGrey8 : .piaGrey2
    }

    private var buttonBackgroundColor: UIColor {
        colorScheme == .dark ? .piaGrey6 : .white
    }

    var body: some View {
        HStack(spacing: 16) {
            leadingSpacerIfNeeded()

            Image(asset: Asset.imageAccessCard)
                .resizable()
                .scaledToFit()
                .frame(width: 90, height: 100)

            middleSpacerIfNeeded()

            VStack(alignment: .center, spacing: 12) {
                Text(L10n.Tiles.Feedback.title)
                    .font(Font(TextStyle.textStyle24.font! as CTFont))
                    .foregroundStyle(.primary)

                HStack(alignment: .center, spacing: 12) {
                    rateButton(
                        image: .init(uiImage: Asset.iconThumbsDown.image),
                        action: ratingManager.handleNegativeRating
                    )

                    rateButton(
                        image: .init(uiImage: Asset.iconThumbsUp.image),
                        action: ratingManager.handlePositiveRating
                    )
                }
            }

            Spacer()

            // Close button
            VStack {
                Button(action: ratingManager.handleFeedbackDismiss) {
                    Image(asset: Asset.iconClose)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 10, height: 10)
                        .padding(6)
                }

                Spacer()
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 15)
        .background(Color(uiColor: cardBackgroungColor))
    }

    @ViewBuilder
    private func leadingSpacerIfNeeded() -> some View {
        if horizontalSizeClass == .regular {
            Spacer()
        }
    }

    @ViewBuilder
    private func middleSpacerIfNeeded() -> some View {
        if horizontalSizeClass != .regular {
            Spacer()
        }
    }

    @ViewBuilder
    private func rateButton(
        image: Image,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            image
                .foregroundStyle(.primary)
        }
        .buttonStyle(.plain)
        .frame(width: 56, height: 56)
        .background(Color(uiColor: buttonBackgroundColor))
        .clipShape(Circle())
        .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 0)
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 2)
    }
}

#Preview {
    ScrollView {
        FeedbackTileView()
    }
}
