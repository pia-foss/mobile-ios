//
//  LatestNewsView.swift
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
import PIADesignSystem
import SwiftUI

/// Pages through news cards, leaving the screen behind them visible.
public struct LatestNewsView: View {
    private enum Metrics {
        /// Keeps the card readable on iPad, Mac Catalyst and the unfolded iPhone Duo.
        static let maxCardWidth: CGFloat = 480
        static let maxCardHeight: CGFloat = 720
        /// Leaves room under the card for the page indicator.
        static let verticalInset: CGFloat = 60
    }

    @StateObject private var store: LatestNewsStore

    public init(cards: [LatestNews.Card], dependencies: LatestNews.Dependencies) {
        _store = StateObject(
            wrappedValue: LatestNewsStore(
                initialState: LatestNews.State(cards: cards),
                dependencies: dependencies
            ))
    }

    public var body: some View {
        TabView {
            ForEach(store.state.cards) { card in
                LatestNewsCardView(
                    card: card,
                    onClose: { store.send(.closeTapped) },
                    onCTA: { store.send(.ctaTapped(card.id)) },
                    onLearnMore: { store.send(.learnMoreTapped($0)) }
                )
                .frame(maxWidth: Metrics.maxCardWidth, maxHeight: Metrics.maxCardHeight)
                .padding(.horizontal, PIASpacing.s20)
                .padding(.vertical, Metrics.verticalInset)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .automatic))
        .indexViewStyle(.page(backgroundDisplayMode: .interactive))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11y.LatestNews.screen)
    }
}

#Preview {
    LatestNewsView(cards: LatestNews.Card.all, dependencies: .init(emit: { _ in }))
}
