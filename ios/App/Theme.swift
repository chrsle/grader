import GraderCore
import SwiftUI
import UIKit

/// The website's colors.
enum Theme {
    /// Behind white text, in light and dark mode. The accent color is for text and icons.
    static let button = color(light: 0x2563EB, dark: 0x2563EB)
    static let green = color(light: 0x15803D, dark: 0x4ADE80)
    static let amber = color(light: 0xA16207, dark: 0xFACC15)
    static let red = color(light: 0xB91C1C, dark: 0xF87171)

    private static func color(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat(hex >> 16 & 0xFF) / 255,
                green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

extension Mark {
    var title: String {
        switch self {
        case .correct: "Correct"
        case .partial: "Partly right"
        case .incorrect: "Incorrect"
        }
    }

    var symbol: String {
        switch self {
        case .correct: "checkmark.circle.fill"
        case .partial: "circle.lefthalf.filled"
        case .incorrect: "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .correct: Theme.green
        case .partial: Theme.amber
        case .incorrect: Theme.red
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 28)
            .padding(.vertical, 11)
            .padding(.horizontal, 16)
            .background(Theme.button, in: RoundedRectangle(cornerRadius: 10))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
    }
}
