//
//  HexColor.swift
//  MADxSync
//
//  A colour from its hex text ("#16a34a"). Moved here, unchanged, out of the old map screen's
//  overlay file when the old screens were removed (App 38, Dec 30 2026): the Service Request and
//  Source Finder plumbing still uses it (see PARKED.md at the top of the project).
//

import UIKit

extension UIColor {
    convenience init(hexString: String) {
        var hex = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.hasPrefix("#") { hex.removeFirst() }

        var rgb: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&rgb)

        let r = CGFloat((rgb >> 16) & 0xFF) / 255.0
        let g = CGFloat((rgb >> 8) & 0xFF) / 255.0
        let b = CGFloat(rgb & 0xFF) / 255.0

        self.init(red: r, green: g, blue: b, alpha: 1.0)
    }
}
