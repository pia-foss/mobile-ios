//
//  LatestNews.swift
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

import Foundation
import PIALocalizations

public enum LatestNews {}

extension LatestNews {

    /// A news card announcing what a release brought.
    public struct Card: Identifiable, Equatable, Sendable {
        public enum ID: Hashable, Sendable {
            case wireGuard
        }

        public let id: ID
        /// The app version that introduced the news, which shows the card once after updating.
        let version: String
        let title: String
        let description: String
        let ctaTitle: String
        let learnMoreURL: URL?

        /// Every card, newest last, as the Help settings history lists them.
        public static let all: [Card] = [.wireGuard]

        public static func cards(forVersion version: String?) -> [Card] {
            all.filter { $0.version == version }
        }

        static let wireGuard = Card(
            id: .wireGuard,
            version: "3.7.1",
            title: L10n.Card.Wireguard.title,
            description: L10n.Card.Wireguard.description,
            ctaTitle: L10n.Card.Wireguard.Cta.activate,
            learnMoreURL: URL(string: "https://www.privateinternetaccess.com/blog/wireguide-all-about-the-wireguard-vpn-protocol/")
        )
    }

    public struct State: Equatable {
        public var cards: [Card]

        public init(cards: [Card]) {
            self.cards = cards
        }
    }

    public enum Action: Equatable {
        case closeTapped
        case ctaTapped(Card.ID)
        case learnMoreTapped(URL)
    }

    /// Everything the screen asks its host to do.
    public enum Output: Equatable, Sendable {
        case close
        /// Closes the screen and runs the card's call to action.
        case activate(Card.ID)
        case open(URL)
    }

    public struct Dependencies: Sendable {
        public var emit: @MainActor (Output) -> Void

        public init(emit: @MainActor @escaping (Output) -> Void) {
            self.emit = emit
        }
    }
}
