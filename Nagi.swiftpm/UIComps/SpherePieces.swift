//
//  SpherePieces.swift
//  Nagi
//
//  Created by SANA on 2/26/26.
//


import SwiftUI

struct EmptySphereHint: View {
    private enum UI {
        static let fillOpacity: CGFloat = 0.02
        static let strokeOpacity: CGFloat = 0.06
    }

    var body: some View {
        Circle()
            .fill(Color.white.opacity(UI.fillOpacity))
            .overlay(Circle().stroke(Color.white.opacity(UI.strokeOpacity), lineWidth: 1))
            .clipShape(Circle())
    }
}

struct CalibratingEyeOverlay: View {
    let pulse: CGFloat

    private enum UI {
        static let fillOpacity: CGFloat = 0.02
        static let strokeOpacity: CGFloat = 0.06

        static let iconSize: CGFloat = 38
        static let iconOpacity: CGFloat = 0.85
        static let pulseBase: CGFloat = 0.98
        static let pulseAmp: CGFloat = 0.03

        static let textOpacity: CGFloat = 0.70
        static let spacing: CGFloat = 12
        static let fontSize: CGFloat = 12

        static let iconName = "eye.slash"
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(UI.fillOpacity))
                .overlay(Circle().stroke(Color.white.opacity(UI.strokeOpacity), lineWidth: 1))

            VStack(spacing: UI.spacing) {
                Image(systemName: UI.iconName)
                    .font(.system(size: UI.iconSize, weight: .semibold))
                    .opacity(UI.iconOpacity)
                    .scaleEffect(UI.pulseBase + UI.pulseAmp * pulse)

                Text("Please close your eyes\nand stay still.")
                    .font(.system(size: UI.fontSize, weight: .medium))
                    .multilineTextAlignment(.center)
                    .opacity(UI.textOpacity)
                    .foregroundStyle(.white)
            }
            .foregroundStyle(.white)
        }
        .clipShape(Circle())
    }
}

struct BarInSphere: View {
    let tiltDeg: Double
    let isActive: Bool

    private enum UI {
        static let fillOpacityActive: CGFloat = 0.55
        static let fillOpacityInactive: CGFloat = 0.25
        static let highlightOpacityActive: CGFloat = 0.12
        static let highlightOpacityInactive: CGFloat = 0.06

        static let backgroundFillOpacity: CGFloat = 0.02
        static let backgroundStrokeOpacity: CGFloat = 0.06

        static let barHeight: CGFloat = 18
        static let highlightHeight: CGFloat = 2

        static let barYOffset: CGFloat = 22
        static let highlightYOffset: CGFloat = 16

        static let blurBar: CGFloat = 0.6
        static let blurHighlight: CGFloat = 0.3

        static let animDuration: Double = 0.18

        static let minTilt: Double = -12
        static let maxTilt: Double = 12

        static let baseRatio: CGFloat = 0.40
        static let maxRatio: CGFloat = 0.94

        static let maxAngle: CGFloat = 18
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width

            let clamped = CGFloat(clamp(tiltDeg, UI.minTilt, UI.maxTilt))
            let norm = abs(clamped) / CGFloat(UI.maxTilt)
            let eased = smoothstep01(norm)

            let length = w * (UI.baseRatio + (UI.maxRatio - UI.baseRatio) * eased)
            let angle = (clamped / CGFloat(UI.maxTilt)) * UI.maxAngle

            ZStack {
                Circle()
                    .fill(Color.white.opacity(UI.backgroundFillOpacity))
                    .overlay(Circle().stroke(Color.white.opacity(UI.backgroundStrokeOpacity), lineWidth: 1))

                Capsule()
                    .fill(Color(hex: NagiUI.ColorHex.accent).opacity(isActive ? UI.fillOpacityActive : UI.fillOpacityInactive))
                    .frame(width: length, height: UI.barHeight)
                    .rotationEffect(.degrees(Double(angle)))
                    .offset(y: UI.barYOffset)
                    .blur(radius: UI.blurBar)
                    .animation(.easeOut(duration: UI.animDuration), value: tiltDeg)

                Capsule()
                    .fill(Color.white.opacity(isActive ? UI.highlightOpacityActive : UI.highlightOpacityInactive))
                    .frame(width: length * 0.90, height: UI.highlightHeight)
                    .rotationEffect(.degrees(Double(angle)))
                    .offset(y: UI.highlightYOffset)
                    .blur(radius: UI.blurHighlight)
                    .animation(.easeOut(duration: UI.animDuration), value: tiltDeg)
            }
            .clipShape(Circle())
        }
    }

    private func smoothstep01(_ t: CGFloat) -> CGFloat {
        let x = min(max(t, 0), 1)
        return x * x * (3 - 2 * x)
    }
}
