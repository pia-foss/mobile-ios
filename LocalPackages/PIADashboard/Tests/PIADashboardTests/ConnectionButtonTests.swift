//
//  ConnectionButtonTests.swift
//  PIADashboardTests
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
    import PIADesignSystem
    import PIALocalizations
    import Testing
    import UIKit

    @testable import PIADashboard

    struct ConnectionButtonTests {

        // MARK: Status

        @Test(
            "Each status takes the UIKit button's colour",
            arguments: [
                (ConnectionButton.Status.connected, UIColor.piaGreen),
                (.disconnected, .piaRedDark),
                (.trustedNetwork, .piaOrange),
                (.connecting, .piaYellowDark),
                (.disconnecting, .piaYellowDark)
            ]
        )
        func tint(status: ConnectionButton.Status, expected: UIColor) {
            #expect(status.tint == expected)
        }

        @Test("Only connecting and disconnecting run the chase")
        func animating() {
            #expect(ConnectionButton.Status.connecting.isAnimating)
            #expect(ConnectionButton.Status.disconnecting.isAnimating)
            #expect(!ConnectionButton.Status.connected.isAnimating)
            #expect(!ConnectionButton.Status.disconnected.isAnimating)
            #expect(!ConnectionButton.Status.trustedNetwork.isAnimating)
        }

        @Test("VoiceOver reads the button as on while connected and until a disconnection completes")
        func accessibilityLabel() {
            let on = L10n.Dashboard.Accessibility.Vpn.Button.isOn
            let off = L10n.Dashboard.Accessibility.Vpn.Button.isOff

            #expect(ConnectionButton.Status.connected.accessibilityLabel == on)
            #expect(ConnectionButton.Status.disconnecting.accessibilityLabel == on)
            #expect(ConnectionButton.Status.connecting.accessibilityLabel == off)
            #expect(ConnectionButton.Status.disconnected.accessibilityLabel == off)
            #expect(ConnectionButton.Status.trustedNetwork.accessibilityLabel == off)
        }

        // MARK: Timing curve

        @Test("The timing curve runs from 0 to 1 and rises fast, like the UIKit control points")
        func curve() {
            let curve = UnitBezier(0.2, 0.88, 0.09, 0.99)

            #expect(curve.value(at: 0) == 0)
            #expect(abs(curve.value(at: 1) - 1) < 1e-6)
            #expect(curve.value(at: -1) == 0)
            #expect(abs(curve.value(at: 2) - 1) < 1e-6)
        }

        @Test("The curve passes through the points the Bézier formula gives", arguments: stride(from: 0.0, through: 1.0, by: 0.05).map { $0 })
        func curvePoints(t: Double) {
            // B(t) = 3(1-t)²t·P1 + 3(1-t)t²·P2 + t³, for P1 = (0.2, 0.88) and P2 = (0.09, 0.99).
            func bezier(_ p1: Double, _ p2: Double) -> Double {
                3 * (1 - t) * (1 - t) * t * p1 + 3 * (1 - t) * t * t * p2 + t * t * t
            }
            let curve = UnitBezier(0.2, 0.88, 0.09, 0.99)

            #expect(abs(curve.value(at: bezier(0.2, 0.09)) - CGFloat(bezier(0.88, 0.99))) < 1e-4)
        }

        @Test("A linear curve gives back its input")
        func linearCurve() {
            let linear = UnitBezier(0, 0, 1, 1)

            for x in stride(from: 0.0, through: 1.0, by: 0.1) {
                #expect(abs(linear.value(at: x) - CGFloat(x)) < 1e-4)
            }
        }

        // MARK: Ring

        @Test("The chase starts empty and transparent")
        func chaseStart() {
            let ring = ConnectionButtonRing.chase(elapsed: 0)

            #expect(ring.start == 0)
            #expect(ring.end == 0)
            #expect(ring.opacity == 0)
        }

        @Test("The tail stays at 12 o'clock for the first 0.3 s while the head runs ahead")
        func chaseTailWaits() {
            let ring = ConnectionButtonRing.chase(elapsed: 0.29)

            #expect(ring.start == 0)
            #expect(ring.end > 0.5)
            #expect(ring.opacity == ring.end)
        }

        @Test("The head completes the circle at 1.5 s and the tail is still behind it")
        func chaseHeadDone() {
            let ring = ConnectionButtonRing.chase(elapsed: 1.6)

            #expect(ring.end == 1)
            #expect(ring.opacity == 1)
            #expect(ring.start < 1)
        }

        @Test("The tail is never ahead of the head", arguments: stride(from: 0.0, to: 4.0, by: 0.05).map { $0 })
        func chaseOrder(elapsed: Double) {
            let ring = ConnectionButtonRing.chase(elapsed: elapsed)

            #expect(ring.start <= ring.end)
        }

        @Test("The chase repeats every 2 s")
        func chaseRepeats() {
            let first = ConnectionButtonRing.chase(elapsed: 0.7)
            let second = ConnectionButtonRing.chase(elapsed: 2.7)

            #expect(abs(first.start - second.start) < 1e-6)
            #expect(abs(first.end - second.end) < 1e-6)
            #expect(abs(first.opacity - second.opacity) < 1e-6)
            #expect(ConnectionButtonRing.chase(elapsed: 4) == ConnectionButtonRing.chase(elapsed: 0))
        }

        @Test("Stopping closes the ring from where the head was, in 0.3 s")
        func settle() {
            let start = ConnectionButtonRing.settle(from: 0.4, elapsed: 0)
            let halfway = ConnectionButtonRing.settle(from: 0.4, elapsed: 0.15)
            let done = ConnectionButtonRing.settle(from: 0.4, elapsed: 0.3)
            let after = ConnectionButtonRing.settle(from: 0.4, elapsed: 1)

            #expect(start == ConnectionButtonRing(start: 0, end: 0.4, opacity: 1))
            #expect(abs(halfway.end - 0.7) < 1e-9)
            #expect(done == .full)
            #expect(after == .full)
        }
    }
#endif
