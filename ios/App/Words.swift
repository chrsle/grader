import SwiftUI

extension LabelStyle where Self == ColumnLabelStyle {
    /// An icon with its words in a column of their own.
    static var column: ColumnLabelStyle { ColumnLabelStyle() }
}

/// The system's label lets long words wrap under the icon at large text sizes, and icons of
/// different widths start the words in different places.
struct ColumnLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        Columns(icon: configuration.icon, words: configuration.title)
    }

    private struct Columns<Icon: View, Words: View>: View {
        let icon: Icon
        let words: Words
        @ScaledMetric private var iconWidth = 26.0

        var body: some View {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                icon.foregroundStyle(.tint).frame(width: iconWidth)
                words
            }
        }
    }
}

extension String {
    /// For a short example, like "1. 3 + 4 = 7", that shouldn't be split between two lines.
    var unbroken: String { replacing(" ", with: "\u{00A0}") }
}
