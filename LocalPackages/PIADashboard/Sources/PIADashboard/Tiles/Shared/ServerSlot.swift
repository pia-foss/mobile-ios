//
//  ServerSlot.swift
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
    import PIAAssetsFlags
    import PIAAssetsMobile
    import PIADesignSystem
    import PIALocalizations
    import SwiftUI

    /// One server in the row of flags the Quick Connect and Favorite Servers tiles draw: its flag over its
    /// country, or a placeholder when the slot is empty.
    struct ServerSlot: View {

        struct Model: Equatable {
            let name: String
            let country: String
            let isOffline: Bool
            let isDedicated: Bool
            let isFavorite: Bool
        }

        enum Metrics {
            static let titleSpacing: CGFloat = 8
            static let slotSpacing: CGFloat = 8
            static let labelSpacing: CGFloat = 4
            static let flagSize: CGFloat = 40
            static let badgeSize: CGFloat = 12
            static let favoriteSize = CGSize(width: 8, height: 7)
            /// Where the UIKit tiles put the heart: on the flag's right edge, a little below its middle.
            static let favoriteOffset = CGSize(width: 20, height: 2)
            static let onlineOpacity: CGFloat = 0.7
            static let offlineOpacity: CGFloat = 0.3
        }

        private let model: Model?
        private let onTap: () -> Void

        /// - Parameters:
        ///   - model: The server; `nil` draws the empty placeholder.
        ///   - onTap: Called when an online server is tapped.
        init(_ model: Model?, onTap: @escaping () -> Void = {}) {
            self.model = model
            self.onTap = onTap
        }

        var body: some View {
            if let model {
                Button(action: onTap) {
                    VStack(spacing: Metrics.labelSpacing) {
                        flag(model)
                        Text(model.country.uppercased())
                            .typography(.caption1, color: .pia.onSurface)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(FlagButtonStyle(isOffline: model.isOffline))
                .disabled(model.isOffline)
                .accessibilityLabel(model.name)
            } else {
                VStack(spacing: Metrics.labelSpacing) {
                    circle(Image(decorative: Asset.Piax.Tiles.quickConnectPlaceholder))
                    // Keeps the flags of empty and filled slots on one line.
                    Text(" ")
                        .typography(.caption1, color: .pia.onSurface)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.Global.empty)
            }
        }

        private func flag(_ model: Model) -> some View {
            circle(Flag.swiftUIImage(forCountry: model.country) ?? Image(decorative: Asset.Piax.Tiles.quickConnectPlaceholder))
                .overlay(alignment: .topTrailing) {
                    if model.isDedicated {
                        Image(decorative: Asset.dipBadge)
                            .resizable()
                            .frame(width: Metrics.badgeSize, height: Metrics.badgeSize)
                    }
                }
                .overlay {
                    if model.isFavorite {
                        Image(decorative: Asset.Piax.Global.favoriteGreen)
                            .resizable()
                            .frame(width: Metrics.favoriteSize.width, height: Metrics.favoriteSize.height)
                            .offset(Metrics.favoriteOffset)
                    }
                }
        }

        private func circle(_ image: Image) -> some View {
            image
                .resizable()
                .scaledToFill()
                .frame(width: Metrics.flagSize, height: Metrics.flagSize)
                .clipShape(Circle())
        }

        /// Dimmed flags, brought to full colour while pressed, as the UIKit tiles did.
        private struct FlagButtonStyle: ButtonStyle {
            let isOffline: Bool

            func makeBody(configuration: Configuration) -> some View {
                configuration.label
                    .opacity(isOffline ? Metrics.offlineOpacity : configuration.isPressed ? 1 : Metrics.onlineOpacity)
            }
        }
    }
#endif
