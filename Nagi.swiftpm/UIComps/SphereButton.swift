//
//  SphereButton.swift
//  Nagi
//
//  Created by SANA on 2/26/26.
//


import SwiftUI

struct SphereButton: View {
    let state: SessionManager.State
    let progress: Double
    let tilt: Double
    let onTap: () -> Void

    private enum UI {
        static let innerPadding: CGFloat = 22

        static let ringInset: CGFloat = 8
        static let ringLineWidth: CGFloat = 4

        static let glowStartRadius: CGFloat = 10
        static let glowEndRadius: CGFloat = 220
        static let glowBlur: CGFloat = 14

        static let coreStrokeOpacity: CGFloat = 0.12
        static let coreShadowOpacity: CGFloat = 0.35
        static let coreShadowRadius: CGFloat = 18
        static let coreShadowY: CGFloat = 12

        static let labelSpacing: CGFloat = 6
        static let labelFontSize: CGFloat = 12
        static let labelTracking: CGFloat = 1
        static let labelOpacity: CGFloat = 0.85
        static let subLabelOpacity: CGFloat = 0.70

        static let runningLabelYOffset: CGFloat = -92
    }

    @State private var pulse: CGFloat = 0

    var body: some View {
        Button(action: onTap) {
            ZStack {
                glowLayer
                coreLayer

                switch state {
                case .idle:
                    EmptySphereHint()
                        .padding(UI.innerPadding)

                case .calibrating:
                    CalibratingEyeOverlay(pulse: pulse)
                        .padding(UI.innerPadding)
                        .transition(.opacity)

                case .running, .paused, .complete:
                    BarInSphere(
                        tiltDeg: tilt,
                        isActive: state == .running
                    )
                    .padding(UI.innerPadding)
                    .transition(.opacity)
                }

                ringLayer

                overlayLabel
                    .offset(y: state == .running ? UI.runningLabelYOffset : 0)
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onChange(of: state) { newState in
            if newState == .calibrating {
                startEyePulse()
            } else {
                stopEyePulse()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sphere control")
        .accessibilityValue(accessibilityValue)
    }

    private var glowLayer: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        Color(hex: NagiUI.ColorHex.accent).opacity(state == .running ? 0.24 : 0.16),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: UI.glowStartRadius,
                    endRadius: UI.glowEndRadius
                )
            )
            .blur(radius: UI.glowBlur)
    }

    private var coreLayer: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.12),
                        Color.white.opacity(0.04)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                Circle().stroke(Color.white.opacity(UI.coreStrokeOpacity), lineWidth: 1)
            )
            .shadow(
                color: .black.opacity(UI.coreShadowOpacity),
                radius: UI.coreShadowRadius,
                x: 0,
                y: UI.coreShadowY
            )
    }

    private var ringLayer: some View {
        Circle()
            .trim(from: 0, to: max(0.02, progress))
            .stroke(
                Color(hex: NagiUI.ColorHex.accent).opacity(state == .running ? 0.9 : 0.25),
                style: StrokeStyle(lineWidth: UI.ringLineWidth, lineCap: .round)
            )
            .rotationEffect(.degrees(-90))
            .padding(UI.ringInset + UI.ringLineWidth / 2)
            .animation(.linear(duration: 0.25), value: progress)
    }

    private var overlayLabel: some View {
        VStack(spacing: UI.labelSpacing) {
            Text(stateText)
                .font(.system(size: UI.labelFontSize, weight: .semibold))
                .tracking(UI.labelTracking)
                .opacity(UI.labelOpacity)
                .foregroundStyle(.white)

            if let secondary = secondaryLabel {
                Text(secondary)
                    .font(.system(size: UI.labelFontSize, weight: .medium))
                    .opacity(UI.subLabelOpacity)
                    .foregroundStyle(.white)
            }
        }
    }

    private var stateText: String {
        switch state {
        case .idle: return ""
        case .calibrating: return ""
        case .running: return "Keep the screen on"
        case .paused: return "PAUSED"
        case .complete: return "COMPLETE"
        }
    }

    private var secondaryLabel: String? {
        switch state {
        case .idle:
            return "Tap to start"
        case .running:
            return "Tap to pause"
        case .paused:
            return "Tap to resume"
        case .calibrating:
            return nil
        case .complete:
            return "Tap to start again"
        }
    }

    private var accessibilityValue: String {
        switch state {
        case .idle: return "Tap to start"
        case .calibrating: return "Calibrating"
        case .running: return "Tap to pause"
        case .paused: return "Tap to resume"
        case .complete: return "Tap to start again"
        }
    }

    private func startEyePulse() {
        pulse = 0
        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
            pulse = 1
        }
    }

    private func stopEyePulse() {
        pulse = 0
    }
}
