import SwiftUI

extension View {
    /// The screen's one main action, in Liquid Glass. Everything else uses the system's controls,
    /// which are already glass.
    func mainButton() -> some View {
        buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .font(.headline)
            .tint(Theme.button)
    }

    /// Floats the main action over the content, where Liquid Glass belongs, so it's always in reach.
    func mainBar(@ViewBuilder _ content: () -> some View) -> some View {
        safeAreaBar(edge: .bottom) {
            VStack(spacing: 10) { content() }
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
        }
        // Solid enough that what scrolls underneath never mixes with the words in the bar.
        .scrollEdgeEffectStyle(.hard, for: .bottom)
    }
}

/// A full-width label for a main button.
struct WideLabel: View {
    let text: String
    var isWorking = false

    init(_ text: String, isWorking: Bool = false) {
        self.text = text
        self.isWorking = isWorking
    }

    var body: some View {
        HStack(spacing: 10) {
            if isWorking { ProgressView().tint(.white) }
            Text(text).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}
