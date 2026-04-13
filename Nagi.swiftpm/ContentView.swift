//
//  ContentView.swift
//  Nagi
//
//  Created by SANA on 2/24/26.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var session = SessionManager()

    private var showsReset: Bool {
        session.state == .paused || session.state == .complete
    }

    var body: some View {
        ZStack {
            background

            VStack(spacing: NagiUI.Layout.vStackSpacing) {
                topBar

                SphereButton(
                    state: session.state,
                    progress: session.progress,
                    tilt: session.debugTiltForUI,
                    onTap: { session.sphereTapAction() }
                )
                .frame(width: NagiUI.Layout.sphereSize, height: NagiUI.Layout.sphereSize)
                .padding(.top, NagiUI.Layout.sphereTopPadding)

                timeBlock

                resetButton
            }
            .padding(.horizontal, NagiUI.Layout.horizontalPadding)
            .padding(.vertical, NagiUI.Layout.verticalPadding)
        }
        .onAppear { session.prepare() }
        .onDisappear { session.teardown() }
    }

    private var background: some View {
        LinearGradient(
            colors: [
                Color(hex: NagiUI.ColorHex.backgroundTop),
                Color(hex: NagiUI.ColorHex.backgroundBottom)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var topBar: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Nagi")
                    .font(.system(size: 34, weight: .semibold))
                    .tracking(2)

                Text("A short spatial audio cycles of calm — stop anytime.")
                    .font(.system(size: 13, weight: .regular))
                    .opacity(0.70)
            }
            .foregroundStyle(.white)

            Spacer()
        }
    }

    private var timeBlock: some View {
        VStack(spacing: 6) {
            Text(session.timeLabel)
                .font(.system(size: NagiUI.Layout.timeFontSize, weight: .semibold, design: .monospaced))
                .tracking(NagiUI.Layout.timeTracking)
                .foregroundStyle(.white)
        }
        .padding(.top, NagiUI.Layout.timeTopPadding)
    }

    private var resetButton: some View {
        Button {
            session.reset()
        } label: {
            Text("Reset")
                .font(.system(size: 14, weight: .medium))
                .frame(maxWidth: .infinity)
                .frame(height: NagiUI.Layout.resetHeight)
                .background(
                    RoundedRectangle(cornerRadius: NagiUI.Layout.resetCornerRadius, style: .continuous)
                        .stroke(Color.white.opacity(NagiUI.Layout.resetStrokeOpacity), lineWidth: 1)
                )
        }
        .foregroundStyle(.white)
        .buttonStyle(.plain)
        .opacity(showsReset ? 1.0 : 0.0)
        .allowsHitTesting(showsReset)
        .padding(.top, NagiUI.Layout.resetTopPadding)
    }
}
