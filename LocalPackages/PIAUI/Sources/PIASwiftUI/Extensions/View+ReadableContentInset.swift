//
//  View+ReadableContentInset.swift
//  PIAUI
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
    import SwiftUI
    import UIKit

    extension View {

        /// Reports the side inset that keeps content to UIKit's readable width (`readableContentGuide`): on wide
        /// screens (regular width, such as iPad) apply it as horizontal padding to keep content a readable width
        /// and centred. Compact widths report 0, where content keeps the full width.
        public func readableContentInset(_ inset: Binding<CGFloat>) -> some View {
            background(ReadableContentInsetReader(inset: inset))
        }
    }

    /// SwiftUI has no readable width, so a UIKit view behind the content reads it from its
    /// `readableContentGuide`, which follows the window size and the text size.
    private struct ReadableContentInsetReader: UIViewRepresentable {
        @Binding var inset: CGFloat

        func makeUIView(context: Context) -> ReaderView {
            let view = ReaderView()
            view.isUserInteractionEnabled = false
            view.onInsetChange = { inset = $0 }
            return view
        }

        func updateUIView(_ uiView: ReaderView, context: Context) {
            uiView.onInsetChange = { inset = $0 }
        }

        final class ReaderView: UIView {
            var onInsetChange: ((CGFloat) -> Void)?
            private var reportedInset: CGFloat?

            override func layoutSubviews() {
                super.layoutSubviews()
                report()
            }

            override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
                super.traitCollectionDidChange(previousTraitCollection)
                // The readable width follows the text size, which doesn't lay the view out again.
                setNeedsLayout()
            }

            private func report() {
                let inset: CGFloat
                if traitCollection.horizontalSizeClass == .regular {
                    inset = max(0, ((bounds.width - readableContentGuide.layoutFrame.width) / 2).rounded())
                } else {
                    inset = 0
                }
                guard inset != reportedInset else { return }
                reportedInset = inset
                // Out of the layout pass, which SwiftUI may be running.
                DispatchQueue.main.async { [weak self] in
                    self?.onInsetChange?(inset)
                }
            }
        }
    }
#endif
