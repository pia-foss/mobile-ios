//
//  ConnectionButtonRing.swift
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
    import CoreGraphics
    import Foundation

    /// Where the connection button's coloured ring is drawn at a given moment: the part of the circle
    /// between `start` and `end` (0 is 12 o'clock, going clockwise), at `opacity`.
    ///
    /// The timings are those of the UIKit `PIAConnectionButton`'s Core Animation group, so the two
    /// buttons move the same way.
    struct ConnectionButtonRing: Equatable {
        var start: CGFloat
        var end: CGFloat
        var opacity: CGFloat

        /// The ring at rest: the whole circle.
        static let full = ConnectionButtonRing(start: 0, end: 1, opacity: 1)

        /// One turn of the chase, which repeats while connecting or disconnecting.
        static let chaseDuration: TimeInterval = 2
        /// How long the ring takes to close after the chase stops.
        static let settleDuration: TimeInterval = 0.3

        private static let curve = UnitBezier(0.2, 0.88, 0.09, 0.99)

        /// The chase, `elapsed` seconds after it started: the head runs round in 1.5 s while the ring
        /// fades in, the tail follows from 0.3 s and catches up at 2 s.
        static func chase(elapsed: TimeInterval) -> Self {
            let t = max(0, elapsed).truncatingRemainder(dividingBy: chaseDuration)
            let head = t < 1.5 ? curve.value(at: t / 1.5) : 1
            let tail = t < 0.3 ? 0 : curve.value(at: (t - 0.3) / 1.7)
            return Self(start: tail, end: head, opacity: head)
        }

        /// After the chase stops: the tail jumps back to 12 o'clock and the head runs on to close the
        /// circle, linearly, from where it was.
        static func settle(from end: CGFloat, elapsed: TimeInterval) -> Self {
            let progress = min(max(0, elapsed) / settleDuration, 1)
            return Self(start: 0, end: end + (1 - end) * progress, opacity: 1)
        }
    }

    /// A cubic Bézier timing curve from (0, 0) to (1, 1), as `CAMediaTimingFunction(controlPoints:)`.
    struct UnitBezier {
        private let ax, bx, cx, ay, by, cy: Double

        init(_ p1x: Double, _ p1y: Double, _ p2x: Double, _ p2y: Double) {
            cx = 3 * p1x
            bx = 3 * (p2x - p1x) - cx
            ax = 1 - cx - bx
            cy = 3 * p1y
            by = 3 * (p2y - p1y) - cy
            ay = 1 - cy - by
        }

        /// The curve's output for a time fraction `x` in 0...1.
        func value(at x: Double) -> CGFloat {
            let x = min(max(x, 0), 1)
            return CGFloat(sampleY(solveT(forX: x)))
        }

        private func sampleX(_ t: Double) -> Double { ((ax * t + bx) * t + cx) * t }
        private func sampleY(_ t: Double) -> Double { ((ay * t + by) * t + cy) * t }
        private func slopeX(_ t: Double) -> Double { (3 * ax * t + 2 * bx) * t + cx }

        private func solveT(forX x: Double) -> Double {
            let epsilon = 1e-7
            // Newton's method converges in a few steps on most of the curve.
            var t = x
            for _ in 0..<8 {
                let error = sampleX(t) - x
                if abs(error) < epsilon { return t }
                let slope = slopeX(t)
                if abs(slope) < 1e-6 { break }
                t -= error / slope
            }
            // Bisection where the curve is too flat for Newton's method.
            var low = 0.0
            var high = 1.0
            t = x
            while low < high {
                let value = sampleX(t)
                if abs(value - x) < epsilon { return t }
                if x > value { low = t } else { high = t }
                t = (high - low) / 2 + low
                if high - low < epsilon { break }
            }
            return t
        }
    }
#endif
