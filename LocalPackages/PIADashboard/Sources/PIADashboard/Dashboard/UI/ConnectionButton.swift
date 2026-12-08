//
//  ConnectionButton.swift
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
    import UIKit

    /// The dashboard's round connect button, a 1:1 port of the UIKit `PIAConnectionButton`: same size,
    /// colours, pressed look and ring animation.
    ///
    /// It has no state of its own beyond its animation, so it is a plain view: the host maps the VPN
    /// status to a `Status` and decides what a tap does (connect, disconnect, ask first).
    public struct ConnectionButton: View {
        public enum Status: Hashable, Sendable {
            case disconnected
            /// Disconnected because Automation trusts the current network.
            case trustedNetwork
            case connecting
            case connected
            case disconnecting

            /// Connecting and disconnecting run the chase animation.
            var isAnimating: Bool {
                self == .connecting || self == .disconnecting
            }

            /// Whether the button reads as on, for VoiceOver; on until a disconnection completes.
            var isOn: Bool {
                self == .connected || self == .disconnecting
            }

            var accessibilityLabel: String {
                isOn ? L10n.Dashboard.Accessibility.Vpn.Button.isOn : L10n.Dashboard.Accessibility.Vpn.Button.isOff
            }

            var tint: UIColor {
                switch self {
                case .connected: .piaGreen
                case .disconnected: .piaRedDark
                case .trustedNetwork: .piaOrange
                case .connecting, .disconnecting: .piaYellowDark
                }
            }
        }

        private struct Settle: Equatable {
            let startedAt: Date
            let fromEnd: CGFloat
        }

        private let status: Status
        private let action: () -> Void

        @State private var chaseStartedAt: Date?
        @State private var settle: Settle?

        public init(status: Status, action: @escaping () -> Void) {
            self.status = status
            self.action = action
        }

        public var body: some View {
            Button(action: action) {
                ring
            }
            .buttonStyle(ConnectionButtonStyle(tint: status.tint))
            .accessibilityLabel(status.accessibilityLabel)
            .accessibilityIdentifier(A11y.Dashboard.connectionButton)
            .onAppear {
                if status.isAnimating, chaseStartedAt == nil {
                    chaseStartedAt = Date()
                }
            }
            .onChange(of: status) { newStatus in
                statusChanged(to: newStatus)
            }
            .task(id: settle) {
                guard settle != nil else { return }
                try? await Task.sleep(nanoseconds: UInt64(ConnectionButtonRing.settleDuration * 1_000_000_000))
                guard !Task.isCancelled else { return }
                settle = nil
            }
        }

        private var ring: some View {
            TimelineView(.animation(minimumInterval: nil, paused: chaseStartedAt == nil && settle == nil)) { context in
                let phase = ringPhase(at: context.date)
                // The colour fades on its own, like the UIKit shape layer's implicit animation, so the
                // ring's position never picks up the colour's animation.
                Color(uiColor: status.tint)
                    .animation(.linear(duration: 0.25), value: status)
                    .mask(
                        Circle()
                            .trim(from: phase.start, to: phase.end)
                            .stroke(lineWidth: ConnectionButtonStyle.Metrics.ringWidth)
                            .rotationEffect(.degrees(-90))
                            .frame(width: ConnectionButtonStyle.Metrics.ringDiameter, height: ConnectionButtonStyle.Metrics.ringDiameter)
                    )
                    .opacity(phase.opacity)
            }
        }

        private func ringPhase(at date: Date) -> ConnectionButtonRing {
            if let chaseStartedAt {
                return .chase(elapsed: date.timeIntervalSince(chaseStartedAt))
            }
            if let settle {
                return .settle(from: settle.fromEnd, elapsed: date.timeIntervalSince(settle.startedAt))
            }
            return .full
        }

        private func statusChanged(to newStatus: Status) {
            let now = Date()
            if newStatus.isAnimating {
                // The UIKit button starts the chase over on every connecting or disconnecting update.
                chaseStartedAt = now
                settle = nil
            } else if let startedAt = chaseStartedAt {
                chaseStartedAt = nil
                settle = Settle(startedAt: now, fromEnd: ConnectionButtonRing.chase(elapsed: now.timeIntervalSince(startedAt)).end)
            }
        }
    }

    /// Draws the border and the icon over the ring, and their pressed look.
    private struct ConnectionButtonStyle: ButtonStyle {
        enum Metrics {
            static let size: CGFloat = 150
            static let borderWidth: CGFloat = 10
            static let ringWidth: CGFloat = 4
            /// The ring is centred on the border's inner edge; the border covers its outer half.
            static let ringDiameter: CGFloat = size - 2 * borderWidth
        }

        let tint: UIColor

        @Environment(\.colorScheme) private var colorScheme

        func makeBody(configuration: Configuration) -> some View {
            ZStack {
                configuration.label

                Image(asset: Asset.Piax.Dashboard.vpnButton)
                    .renderingMode(.template)
                    .foregroundColor(Color(uiColor: configuration.isPressed ? tint.highlighted : tint))

                Circle()
                    .strokeBorder(Color(uiColor: borderColor(isPressed: configuration.isPressed)), lineWidth: Metrics.borderWidth)
            }
            .frame(width: Metrics.size, height: Metrics.size)
            // UIKit hit-tests the button's square bounds, not the circle.
            .contentShape(Rectangle())
        }

        private func borderColor(isPressed: Bool) -> UIColor {
            switch (colorScheme, isPressed) {
            case (.dark, false): .piaGrey10
            case (.dark, true): .piaGrey7
            case (_, false): .piaGrey2
            case (_, true): .piaGrey2Light
            }
        }
    }

    extension UIColor {
        /// How a custom `UIButton` draws its image while pressed: each channel at 136/255, measured on the
        /// UIKit button.
        fileprivate var highlighted: UIColor {
            var red: CGFloat = 0
            var green: CGFloat = 0
            var blue: CGFloat = 0
            var alpha: CGFloat = 0
            guard getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return self }
            let factor: CGFloat = 136 / 255
            return UIColor(red: red * factor, green: green * factor, blue: blue * factor, alpha: alpha)
        }
    }

    #if DEBUG
        private struct ConnectionButtonGallery: View {
            private let statuses: [ConnectionButton.Status] = [
                .disconnected, .trustedNetwork, .connecting, .connected, .disconnecting
            ]

            var body: some View {
                ScrollView {
                    VStack(spacing: PIASpacing.s24) {
                        ForEach(statuses, id: \.self) { status in
                            VStack(spacing: PIASpacing.s8) {
                                ConnectionButton(status: status, action: {})
                                Text(String(describing: status))
                                    .typography(.caption1, color: .pia.onSurface)
                            }
                        }
                    }
                    .padding(PIASpacing.s24)
                    .frame(maxWidth: .infinity)
                }
                .background(Color.pia.background)
            }
        }

        /// Tap to go round disconnected → connecting → connected → disconnecting.
        private struct ConnectionButtonCycle: View {
            @State private var status: ConnectionButton.Status = .disconnected

            var body: some View {
                ConnectionButton(status: status) {
                    switch status {
                    case .disconnected, .trustedNetwork: status = .connecting
                    case .connecting: status = .connected
                    case .connected: status = .disconnecting
                    case .disconnecting: status = .disconnected
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.pia.background)
            }
        }

        #Preview("States, light") {
            ConnectionButtonGallery()
        }

        #Preview("States, dark") {
            ConnectionButtonGallery()
                .environment(\.colorScheme, .dark)
        }

        #Preview("Tap to cycle") {
            ConnectionButtonCycle()
        }
    #endif
#endif
