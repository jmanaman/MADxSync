//
//  FlowRow.swift
//  MADxSync
//
//  A ROW THAT WRAPS (App 29i, Dec 27 2026). Justin: "It's got to work on a phone."
//
//  A card's buttons sit side by side on an iPad. On a phone the same row is half as wide: the buttons that
//  do not fit go down to the next line, at their full size, instead of being squeezed until their words are
//  cut off. One layout for every width, so no screen needs a phone version of its own.
//
//  The arithmetic is by itself (place), so it is tested with no screen.
//

import SwiftUI

struct FlowRow: Layout {
    var spacing: CGFloat = 8          // between two things on a line
    var lineSpacing: CGFloat = 8      // between two lines

    /// Where each thing goes, and how big the whole is. sizes: each thing's own size, in order.
    /// A thing wider than the row has a line to itself and is given the row's width.
    nonisolated static func place(_ sizes: [CGSize], width: CGFloat, spacing: CGFloat, lineSpacing: CGFloat) -> (at: [CGPoint], widths: [CGFloat], size: CGSize) {
        var at: [CGPoint] = [], widths: [CGFloat] = []
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for size in sizes {
            let w = min(size.width, width)
            if x > 0 && x + w > width {             // it does not fit on this line: the next one
                y += line + lineSpacing
                x = 0; line = 0
            }
            at.append(CGPoint(x: x, y: y)); widths.append(w)
            x += w + spacing
            line = max(line, size.height)
            widest = max(widest, x - spacing)
        }
        return (at, widths, CGSize(width: widest, height: sizes.isEmpty ? 0 : y + line))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return FlowRow.place(sizes, width: proposal.width ?? .greatestFiniteMagnitude, spacing: spacing, lineSpacing: lineSpacing).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let put = FlowRow.place(sizes, width: bounds.width, spacing: spacing, lineSpacing: lineSpacing)
        for (i, view) in subviews.enumerated() {
            view.place(at: CGPoint(x: bounds.minX + put.at[i].x, y: bounds.minY + put.at[i].y), anchor: .topLeading,
                       proposal: ProposedViewSize(width: put.widths[i], height: sizes[i].height))
        }
    }
}
