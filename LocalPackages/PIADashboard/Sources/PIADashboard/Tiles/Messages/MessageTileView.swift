//
//  MessageTileView.swift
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

    /// The fixed tile with an in-app message. Tapping the text runs the message's action when it has a link.
    public struct MessageTileView: View {
        private let message: Dashboard.Message
        private let onOpen: () -> Void
        private let onDismiss: () -> Void

        private enum Metrics {
            static let leadingPadding: CGFloat = 25
            static let topPadding: CGFloat = 13
            static let iconSize: CGFloat = 25
            static let iconSpacing: CGFloat = 10
            static let closeIconSize: CGFloat = 10
            static let closeButtonSize: CGFloat = 40
        }

        public init(message: Dashboard.Message, onOpen: @escaping () -> Void, onDismiss: @escaping () -> Void) {
            self.message = message
            self.onOpen = onOpen
            self.onDismiss = onDismiss
        }

        public var body: some View {
            HStack(alignment: .top, spacing: Metrics.iconSpacing) {
                Image(asset: Asset.iconAlert)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(accentColor)
                    .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                    .accessibilityHidden(true)

                messageText
                    .frame(maxWidth: .infinity, alignment: .leading)

                closeButton
            }
            .padding(.leading, Metrics.leadingPadding)
            .padding(.top, Metrics.topPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.pia.surfaceContainerSecondary)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11y.Tiles.messages)
        }

        @ViewBuilder
        private var messageText: some View {
            let text = Text(message.attributedText(linkColor: accentColor))
                .typography(.body2, color: .pia.onSurface)
                .fixedSize(horizontal: false, vertical: true)
            if message.link == nil {
                text
            } else {
                Button(action: onOpen) { text }
                    .buttonStyle(.plain)
            }
        }

        private var closeButton: some View {
            Button(action: onDismiss) {
                Image(decorative: Asset.iconClose)
                    .resizable()
                    .frame(width: Metrics.closeIconSize, height: Metrics.closeIconSize)
                    .frame(width: Metrics.closeButtonSize, height: Metrics.closeButtonSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Global.close)
            .accessibilityIdentifier(A11y.Tiles.messagesDismiss)
        }

        private var accentColor: Color {
            switch message.level {
            case .api: .pia.primary
            case .system: .pia.onWarningOutline
            }
        }
    }

    extension Dashboard.Message {
        /// The text with the link in place of `$1`, in `linkColor`.
        func attributedText(linkColor: Color) -> AttributedString {
            var text = AttributedString(self.text.replacingOccurrences(of: "$1", with: link ?? ""))
            if let link, !link.isEmpty, let range = text.range(of: link) {
                text[range].foregroundColor = linkColor
            }
            return text
        }
    }

    #if DEBUG
        extension Dashboard.Message {
            static let previewAPI = Self(
                text: "A new version of the app is available. $1",
                link: "Update now",
                level: .api
            )
            static let previewSystem = Self(
                text: "Your dedicated IP expires in 5 days. $1",
                link: "Renew it",
                level: .system
            )
        }

        private struct MessageTilePreview: View {
            var body: some View {
                VStack(spacing: 1) {
                    ForEach([Dashboard.Message.previewAPI, .previewSystem, .init(text: "Settings updated.", level: .system)], id: \.text) {
                        message in
                        TileContainer(tile: .messages) {
                            MessageTileView(message: message, onOpen: {}, onDismiss: {})
                        }
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color.pia.outline)
            }
        }

        #Preview("Light") {
            MessageTilePreview()
        }

        #Preview("Dark") {
            MessageTilePreview()
                .environment(\.colorScheme, .dark)
        }
    #endif
#endif
