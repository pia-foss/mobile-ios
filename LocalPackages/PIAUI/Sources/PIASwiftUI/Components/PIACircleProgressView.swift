//
//  PIACircleProgressView.swift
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

/// Indeterminate progress as two concentric arcs spinning in opposite directions around a fixed dot.
///
/// The SwiftUI version of the UIKit `CircleProgressView`, with the same geometry: the outer arc sits
/// just inside the frame, the inner one at 75% of its radius and the dot at 35%. Each arc covers
/// three quarters of a circle and turns once every three seconds.
public struct PIACircleProgressView: View {
    private enum Metrics {
        static let innerRadiusRatio: CGFloat = 0.75
        static let dotRadiusRatio: CGFloat = 0.35
        static let arcLength: CGFloat = 0.75
        static let revolution: TimeInterval = 3
    }

    private let size: CGFloat
    private let thickness: CGFloat
    private let outerColor: Color
    private let innerColor: Color
    private let dotColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSpinning = false

    public init(
        size: CGFloat = 110,
        thickness: CGFloat = 5,
        outerColor: Color = .pia.primary,
        innerColor: Color = .pia.outline,
        dotColor: Color = .pia.primary.opacity(0.75)
    ) {
        self.size = size
        self.thickness = thickness
        self.outerColor = outerColor
        self.innerColor = innerColor
        self.dotColor = dotColor
    }

    public var body: some View {
        let outerRadius = size / 2 - thickness
        ZStack {
            arc(radius: outerRadius, color: outerColor)
                // Starts with its gap at the bottom right, as the UIKit version did.
                .rotationEffect(.degrees(isSpinning ? 450 : 90))

            arc(radius: outerRadius * Metrics.innerRadiusRatio, color: innerColor)
                .rotationEffect(.degrees(isSpinning ? -360 : 0))

            Circle()
                .fill(dotColor)
                .frame(
                    width: outerRadius * Metrics.dotRadiusRatio * 2,
                    height: outerRadius * Metrics.dotRadiusRatio * 2
                )
        }
        .frame(width: size, height: size)
        .animation(
            reduceMotion ? nil : .linear(duration: Metrics.revolution).repeatForever(autoreverses: false),
            value: isSpinning
        )
        .onAppear { isSpinning = true }
        .accessibilityHidden(true)
    }

    private func arc(radius: CGFloat, color: Color) -> some View {
        Circle()
            .trim(from: 0, to: Metrics.arcLength)
            .stroke(color, style: StrokeStyle(lineWidth: thickness))
            .frame(width: radius * 2, height: radius * 2)
    }
}

#Preview {
    VStack(spacing: PIASpacing.s32) {
        PIACircleProgressView()
        PIACircleProgressView(size: 60, thickness: 3)
    }
    .padding(PIASpacing.s32)
}
