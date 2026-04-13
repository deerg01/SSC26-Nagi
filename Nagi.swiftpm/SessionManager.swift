//
//  SessionManager.swift
//  Nagi
//
//  Created by SANA on 2/24/26.
//
// TODO: BackgroundMode활성화.. audio 재생이 끊기지 않게 해야하는데

import Foundation
import SwiftUI

@MainActor
final class SessionManager: ObservableObject {

    enum State { case idle, calibrating, running, paused, complete }

    @Published var state: State = .idle
    @Published var remaining: TimeInterval = 12 * 60
    @Published private(set) var debugTiltForUI: Double = 0
    @Published private(set) var calibratingSecondsLeft: Int = 0

    private let motion = MotionSystem()
    private let audio = AudioSystem()

    private var calibrationTask: Task<Void, Never>?
    private var countdownTask: Task<Void, Never>?
    private var updateTask: Task<Void, Never>?
    private var testTask: Task<Void, Never>?

    let total: TimeInterval = 12 * 60
    private let loopLength: TimeInterval = 3 * 60
    private let updateHz: Double = 60

    private let intensityMultiplier: Double = 1.0

    // Sensitivity tuning
    private let gateStartDeg: Double = 3.0
    private let gateFullDeg: Double = 10.0
    private let softDeg: Double = 7.0

    private var sessionStart: Date?
    private var pausedAt: Date?
    private var pausedAccumulated: TimeInterval = 0

    private var testScenarioEnabled: Bool = false
    private var testTiltDeg: Double = 0

    var progress: Double {
        guard total > 0 else { return 0 }
        return 1 - (remaining / total)
    }

    var timeLabel: String {
        let t = Int(max(0, remaining))
        let m = t / 60
        let s = t % 60
        return String(format: "%02d:%02d", m, s)
    }

    // MARK: - App lifecycle hooks

    func handleDidEnterBackground() {
        Task { @MainActor in
            await audio.ensureActiveSession()
        }
    }

    func handleDidBecomeActive() {
        Task { @MainActor in
            await audio.ensureActiveSession()
            await audio.ensureEngineRunningIfNeeded(shouldBePlaying: state == .running || state == .paused)
        }
    }

    // MARK: - Lifecycle

    func prepare() {
        Task { @MainActor in
            await audio.prepare()
            await motion.prepare()
            await audio.ensureActiveSession()
        }
    }

    func teardown() {
        finish()
        Task { @MainActor in
            await motion.stop()
            await audio.stop()
        }
    }

    // MARK: - Sphere tap router

    func sphereTapAction() {
        switch state {
        case .idle:
            startCalibrationThenRun()
        case .running:
            pause()
        case .paused:
            resume()
        case .complete:
            reset()
            startCalibrationThenRun()
        case .calibrating:
            break
        }
    }

    // MARK: - Controls

    func pause() {
        guard state == .running else { return }
        state = .paused

        pausedAt = Date()

        countdownTask?.cancel()
        countdownTask = nil
        updateTask?.cancel()
        updateTask = nil

        Task { @MainActor in
            await audio.pauseToAnchorOnly()
        }
    }

    private func resume() {
        guard state == .paused else { return }
        state = .running

        if let p = pausedAt {
            pausedAccumulated += Date().timeIntervalSince(p)
        }
        pausedAt = nil

        audio.setIntensity(multiplier: intensityMultiplier)
        audio.resumeFromAnchorOnly()

        startCountdownLoop()
        startUpdateLoop()
    }

    func cancelCalibration() {
        guard state == .calibrating else { return }
        calibrationTask?.cancel()
        calibrationTask = nil
        calibratingSecondsLeft = 0
        state = .idle

        Task { @MainActor in
            await audio.stopWithFade()
            await motion.stop()
        }
    }

    func reset() {
        cancelAllTasks()

        remaining = total
        debugTiltForUI = 0
        calibratingSecondsLeft = 0
        state = .idle

        testScenarioEnabled = false
        testTiltDeg = 0

        sessionStart = nil
        pausedAt = nil
        pausedAccumulated = 0

        Task { @MainActor in
            await audio.stopWithFade()
            await motion.stop()
        }
    }

    func finish() {
        cancelAllTasks()
        if state != .idle { state = .complete }

        Task { @MainActor in
            await audio.endSessionWithFade()
            await motion.stop()
        }
    }

    // MARK: - Calibration + Start

    private func startCalibrationThenRun() {
        cancelAllTasks()
        state = .calibrating
        calibratingSecondsLeft = 3

        Task { @MainActor in
            await motion.start()
            await audio.start()
            await audio.ensureActiveSession()
            audio.setIntensity(multiplier: intensityMultiplier)
        }

        calibrationTask = Task { @MainActor [weak self] in
            guard let self else { return }

            do {
                try await Task.sleep(nanoseconds: 1_000_000_000)
                self.calibratingSecondsLeft = 2
                try await Task.sleep(nanoseconds: 1_000_000_000)
                self.calibratingSecondsLeft = 1
            } catch {
                return
            }

            await self.motion.calibrate(duration: 0.9, settle: 0.4)
            self.calibratingSecondsLeft = 0
            self.startSession()
        }
    }

    private func startSession() {
        state = .running
        remaining = total

        sessionStart = Date()
        pausedAt = nil
        pausedAccumulated = 0

        audio.setIntensity(multiplier: intensityMultiplier)
        audio.beginSession()

        startCountdownLoop()
        startUpdateLoop()
    }

    private func startCountdownLoop() {
        countdownTask?.cancel()
        countdownTask = Task { @MainActor [weak self] in
            guard let self else { return }

            while self.state == .running {
                do { try await Task.sleep(nanoseconds: 200_000_000) } // 0.2s UI refresh
                catch { return }

                guard let start = self.sessionStart else { continue }

                let elapsed = Date().timeIntervalSince(start) - self.pausedAccumulated
                let newRemaining = self.total - elapsed
                self.remaining = max(0, newRemaining)

                if self.remaining <= 0 {
                    self.finish()
                    return
                }
            }
        }
    }

    private func startUpdateLoop() {
        updateTask?.cancel()
        updateTask = Task { @MainActor [weak self] in
            guard let self else { return }

            let dtNs = UInt64(1_000_000_000 / self.updateHz)

            while self.state == .running {
                do { try await Task.sleep(nanoseconds: dtNs) }
                catch { return }

                let elapsed: TimeInterval
                if let start = self.sessionStart {
                    elapsed = Date().timeIntervalSince(start) - self.pausedAccumulated
                } else {
                    elapsed = self.total - self.remaining
                }

                let env = self.envelope(elapsed: elapsed)

                let tiltDeg: Double = self.testScenarioEnabled ? self.testTiltDeg : self.motion.relativeTiltDeg
                let filtered = self.motion.filterTiltDeg(tiltDeg)
                self.debugTiltForUI = filtered

                let absTilt = abs(filtered)
                let motionGate = smoothstep(self.gateStartDeg, self.gateFullDeg, absTilt)

                let gatedAmount = env.compensationAmount * motionGate
                let gatedFade = env.compensationFade * (motionGate * motionGate)

                let compressed = tanh(filtered / self.softDeg) * self.softDeg
                let angleRad = deg2rad(-compressed * self.intensityMultiplier)

                self.audio.update(
                    compensationAngleRad: angleRad,
                    compensationAmount: gatedAmount,
                    compensationFade: gatedFade
                )
            }
        }
    }

    // MARK: - Envelope

    private struct Envelope {
        var compensationAmount: Double
        var compensationFade: Double
    }

    private func envelope(elapsed: TimeInterval) -> Envelope {
        let loopIndex = Int(elapsed / loopLength)
        let loopT = elapsed.truncatingRemainder(dividingBy: loopLength)
        let loopBoost = 1.0 + (Double(loopIndex) * 0.03)

        let t = loopT
        var amount: Double = 0
        var fade: Double = 0

        if t < 30 {
            let x = smoothstep(0, 30, t)
            amount = 0.15 * x
            fade = 0.15 * x
        } else if t < 90 {
            let x = smoothstep(30, 90, t)
            amount = lerp(0.15, 0.85, x)
            fade = lerp(0.15, 0.90, x)
        } else if t < 150 {
            let x = smoothstep(90, 150, t)
            amount = lerp(0.85, 1.00, x)
            fade = 0.95
        } else {
            let x = smoothstep(150, 180, t)
            amount = lerp(1.00, 0.25, x)
            fade = lerp(0.95, 0.35, x)
        }

        if t > 170 {
            let x = smoothstep(170, 180, t)
            amount = lerp(amount, 0.08, x)
            fade = lerp(fade, 0.20, x)
        }

        amount *= loopBoost

        return Envelope(
            compensationAmount: clamp(amount, 0, 1),
            compensationFade: clamp(fade, 0, 1)
        )
    }

    private func cancelAllTasks() {
        calibrationTask?.cancel()
        countdownTask?.cancel()
        updateTask?.cancel()
        testTask?.cancel()
        calibrationTask = nil
        countdownTask = nil
        updateTask = nil
        testTask = nil
    }
}
