//
//  AudioSystem.swift
//  Nagi
//
//  Created by SANA on 2/25/26.
//


import Foundation
import AVFoundation

@MainActor
final class AudioSystem {

    private let engine = AVAudioEngine()
    private let environment = AVAudioEnvironmentNode()

    private let anchorPlayer = AVAudioPlayerNode()
    private let compPlayer = AVAudioPlayerNode()

    private var anchorBuffer: AVAudioPCMBuffer?
    private var compBuffer: AVAudioPCMBuffer?

    private var isPrepared = false
    private var isRunning = false

    private var intensityMultiplier: Double = 1.0
    private let compVolumeCap: Float = 0.38

    func prepare() async {
        guard !isPrepared else { return }

        environment.renderingAlgorithm = .HRTF
        environment.distanceAttenuationParameters.distanceAttenuationModel = .linear
        environment.listenerPosition = AVAudio3DPoint(x: 0, y: 0, z: 0)

        engine.attach(environment)
        engine.attach(anchorPlayer)
        engine.attach(compPlayer)

        engine.connect(anchorPlayer, to: environment, format: nil)
        engine.connect(compPlayer, to: environment, format: nil)
        engine.connect(environment, to: engine.mainMixerNode, format: nil)

        anchorBuffer = loadWav(named: "anchor")
        compBuffer = loadWav(named: "compensation")
        if compBuffer == nil { compBuffer = anchorBuffer }

        anchorPlayer.position = AVAudio3DPoint(x: 0, y: 0, z: -1)
        compPlayer.position = AVAudio3DPoint(x: 0, y: 0, z: -1)

        anchorPlayer.volume = 0.85
        compPlayer.volume = 0.0

        await ensureActiveSession()

        isPrepared = true
    }

    func start() async {
        await prepare()
        guard !isRunning else { return }

        do {
            try engine.start()
            isRunning = true
        } catch {
            isRunning = false
        }
    }

    func stop() async {
        anchorPlayer.stop()
        compPlayer.stop()
        engine.stop()
        isRunning = false
    }

    func setIntensity(multiplier: Double) {
        intensityMultiplier = multiplier
    }

    func beginSession() {
        guard isPrepared else { return }

        // 엔진이 멈춰있으면 다시 시작 시도
        if !engine.isRunning {
            try? engine.start()
            isRunning = engine.isRunning
        }

        if let b = anchorBuffer {
            anchorPlayer.stop()
            anchorPlayer.scheduleBuffer(b, at: nil, options: [.loops])
        }
        if let b = compBuffer {
            compPlayer.stop()
            compPlayer.scheduleBuffer(b, at: nil, options: [.loops])
        }

        anchorPlayer.volume = 0.85
        compPlayer.volume = 0.0

        anchorPlayer.play()
        compPlayer.play()
    }

    func update(compensationAngleRad: Double, compensationAmount: Double, compensationFade: Double) {
        guard engine.isRunning else { return }

        anchorPlayer.position = AVAudio3DPoint(x: 0, y: 0, z: -1)

        let radius: Double = 1.0
        let scaled = compensationAngleRad * compensationAmount

        let x = sin(scaled) * radius
        let z = -cos(scaled) * radius

        compPlayer.position = AVAudio3DPoint(x: Float(x), y: 0, z: Float(z))

        let vol = clamp(compensationFade, 0, 1)
        compPlayer.volume = min(Float(vol), compVolumeCap)
    }

    func pauseToAnchorOnly() async {
        compPlayer.position = AVAudio3DPoint(x: 0, y: 0, z: -1)
        await fade(player: compPlayer, to: 0.0, duration: 0.6)
        anchorPlayer.volume = 0.85
    }

    func resumeFromAnchorOnly() { }

    func endSessionWithFade() async {
        guard engine.isRunning else { return }

        compPlayer.position = AVAudio3DPoint(x: 0, y: 0, z: -1)
        await fade(player: compPlayer, to: 0.0, duration: 2.0)

        try? await Task.sleep(nanoseconds: 1_000_000_000)

        await fade(player: anchorPlayer, to: 0.0, duration: 1.0)

        anchorPlayer.stop()
        compPlayer.stop()
    }

    func stopWithFade() async {
        if !engine.isRunning {
            anchorPlayer.stop()
            compPlayer.stop()
            engine.stop()
            isRunning = false
            return
        }

        compPlayer.position = AVAudio3DPoint(x: 0, y: 0, z: -1)
        await fade(player: compPlayer, to: 0.0, duration: 0.6)

        await fade(player: anchorPlayer, to: 0.0, duration: 0.8)

        anchorPlayer.stop()
        compPlayer.stop()
        engine.stop()
        isRunning = false
    }

    // MARK: - Background/lock resilience helpers

    func ensureActiveSession() async {
        let session = AVAudioSession.sharedInstance()
        do {
            // mixWithOthers가 꼭 필요 없으면 비워두는 게 예측 가능
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            // ignore
        }
    }

    func ensureEngineRunningIfNeeded(shouldBePlaying: Bool) async {
        await ensureActiveSession()
        guard shouldBePlaying else { return }

        if !engine.isRunning {
            do { try engine.start() } catch { }
        }

        // 안전하게 play 재호출(이미 playing이어도 큰 문제 없음)
        anchorPlayer.play()
        compPlayer.play()
    }

    // MARK: - Helpers

    private func fade(player: AVAudioPlayerNode, to target: Float, duration: TimeInterval) async {
        let steps = max(1, Int(duration * 60))
        let start = player.volume
        for i in 0..<steps {
            let t = Double(i) / Double(max(1, steps - 1))
            let v = Float(Double(start) + (Double(target - start) * t))
            player.volume = v
            do { try await Task.sleep(nanoseconds: UInt64(1_000_000_000 / 60)) }
            catch { return }
        }
        player.volume = target
    }

    private func loadWav(named name: String) -> AVAudioPCMBuffer? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "wav") else {
            print("Missing wav:", name)
            return nil
        }

        do {
            let file = try AVAudioFile(forReading: url)
            guard let buffer = AVAudioPCMBuffer(
                pcmFormat: file.processingFormat,
                frameCapacity: AVAudioFrameCount(file.length)
            ) else { return nil }

            try file.read(into: buffer)
            return buffer
        } catch {
            print("Failed to load wav:", name, error)
            return nil
        }
    }
}
