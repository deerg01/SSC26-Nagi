//
//  MotionSystem.swift
//  Nagi
//
//  Created by SANA on 2/25/26.
//

import Foundation
import CoreMotion

@MainActor
final class MotionSystem {

    private let headphone = CMHeadphoneMotionManager()
    private let motion = CMMotionManager()

    private var headRefPitch: Double = 0
    private var deviceRefPitch: Double = 0

    private(set) var headPitchDeg: Double = 0
    private(set) var devicePitchDeg: Double = 0

    private var hasHeadSample = false
    private var hasDeviceSample = false

    private var filteredTiltDeg: Double = 0

    private let deadZoneDeg: Double = 1.5
    private let smoothingAlpha: Double = 0.06

    var relativeTiltDeg: Double {
        (devicePitchDeg - deviceRefPitch) - (headPitchDeg - headRefPitch)
    }

    func prepare() async { }

    func start() async {
        if headphone.isDeviceMotionAvailable {
            headphone.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
                guard let self, let m = motion else { return }
                self.headPitchDeg = Self.pitchDeg(fromGravity: m.gravity)
                self.hasHeadSample = true
            }
        }

        if motion.isDeviceMotionAvailable {
            motion.deviceMotionUpdateInterval = 1.0 / 60.0
            motion.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] motion, _ in
                guard let self, let m = motion else { return }
                self.devicePitchDeg = Self.pitchDeg(fromGravity: m.gravity)
                self.hasDeviceSample = true
            }
        }
    }

    func stop() async {
        headphone.stopDeviceMotionUpdates()
        motion.stopDeviceMotionUpdates()
        hasHeadSample = false
        hasDeviceSample = false
    }

    func calibrate(duration: TimeInterval = 1.0, settle: TimeInterval = 0.4) async {
        let waitStart = Date()
        while (!(hasHeadSample && hasDeviceSample)) && Date().timeIntervalSince(waitStart) < 1.5 {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        if settle > 0 {
            try? await Task.sleep(nanoseconds: UInt64(settle * 1_000_000_000))
        }

        let start = Date()
        var headSum: Double = 0
        var deviceSum: Double = 0
        var count: Int = 0

        while Date().timeIntervalSince(start) < duration {
            if hasHeadSample && hasDeviceSample {
                headSum += headPitchDeg
                deviceSum += devicePitchDeg
                count += 1
            }
            try? await Task.sleep(nanoseconds: 16_666_667) // up to 60Hz
        }

        if count > 0 {
            headRefPitch = headSum / Double(count)
            deviceRefPitch = deviceSum / Double(count)
        } else {
            headRefPitch = headPitchDeg
            deviceRefPitch = devicePitchDeg
        }

        filteredTiltDeg = 0
    }

    func filterTiltDeg(_ rawTiltDeg: Double) -> Double {
        let dz: Double
        if abs(rawTiltDeg) < deadZoneDeg {
            dz = 0
        } else {
            dz = rawTiltDeg - Self.sign(rawTiltDeg) * deadZoneDeg
        }

        filteredTiltDeg = filteredTiltDeg + (dz - filteredTiltDeg) * smoothingAlpha
        return filteredTiltDeg
    }

    private static func sign(_ x: Double) -> Double { x < 0 ? -1 : 1 }

    private static func pitchDeg(fromGravity g: CMAcceleration) -> Double {
        let pitch = atan2(g.x, sqrt(g.y * g.y + g.z * g.z))
        return pitch * 180.0 / .pi
    }
}
