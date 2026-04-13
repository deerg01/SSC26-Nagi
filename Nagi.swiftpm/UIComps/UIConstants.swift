import SwiftUI

enum NagiUI {
    enum ColorHex {
        static let backgroundTop: UInt32 = 0x0A0E14
        static let backgroundBottom: UInt32 = 0x1A222D
        static let accent: UInt32 = 0x4AF2FF
    }

    enum Layout {
        static let vStackSpacing: CGFloat = 18
        static let horizontalPadding: CGFloat = 22
        static let verticalPadding: CGFloat = 24

        static let sphereSize: CGFloat = 320
        static let sphereTopPadding: CGFloat = 10

        static let timeTopPadding: CGFloat = 2
        static let timeFontSize: CGFloat = 54
        static let timeTracking: CGFloat = 1.2

        static let resetTopPadding: CGFloat = 6
        static let resetHeight: CGFloat = 46
        static let resetCornerRadius: CGFloat = 16
        static let resetStrokeOpacity: CGFloat = 0.18
    }
}
