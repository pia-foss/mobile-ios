//
//  RegionTile+Map.swift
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

    extension RegionTile.Location {
        /// The map graphic's edges. It is cut at 168.12°W, so it wraps around past 180°.
        private enum MapBounds {
            static let topLatitude = 83.65
            static let bottomLatitude = -56.0
            static let leftLongitude = -168.12
            static let rightLongitude = -169.65
        }

        /// Where the location is on a map of `size`, or `nil` when the map doesn't show it.
        func point(onMapOf size: CGSize) -> CGPoint? {
            // Shifts longitudes west of the left edge past 180°, to [-168, 192].
            let longitude = longitude < MapBounds.leftLongitude ? longitude + 360 : longitude
            let unitX = (longitude - MapBounds.leftLongitude) / (MapBounds.rightLongitude + 360 - MapBounds.leftLongitude)

            let top = Self.millerProjection(of: MapBounds.topLatitude)
            let bottom = Self.millerProjection(of: MapBounds.bottomLatitude)
            let unitY = (top - Self.millerProjection(of: latitude)) / (top - bottom)

            guard (0..<1).contains(unitX), (0..<1).contains(unitY) else { return nil }
            return CGPoint(x: unitX * size.width, y: unitY * size.height)
        }

        /// The map uses the Miller cylindrical projection.
        private static func millerProjection(of latitude: Double) -> Double {
            1.25 * log(tan(.pi / 4 + 0.4 * latitude * .pi / 180))
        }
    }
#endif
