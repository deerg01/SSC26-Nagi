//
//  Math.swift
//  Nagi
//
//  Created by SANA on 2/25/26.
//


import Foundation
import SwiftUI

func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
    a + (b - a) * t
}

func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
    if edge0 == edge1 { return 0 }
    let t = clamp((x - edge0) / (edge1 - edge0), 0, 1)
    return t * t * (3 - 2 * t)
}

func clamp<T: Comparable>(_ x: T, _ a: T, _ b: T) -> T {
    min(max(x, a), b)
}

func deg2rad(_ deg: Double) -> Double { deg * .pi / 180.0 }

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
