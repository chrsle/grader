import Foundation

/// A piece of text and where it was on the page. `y` grows downward.
public struct TextBox: Equatable, Sendable {
    public let text: String
    public let x: Double
    public let y: Double
    public let height: Double

    public init(text: String, x: Double, y: Double, height: Double) {
        self.text = text
        self.x = x
        self.y = y
        self.height = height
    }
}

public enum TextRows {
    /// Puts pieces back into lines. Photo reading often finds "3." and the answer beside it
    /// as two pieces, and returns them in no useful order.
    public static func join(_ boxes: [TextBox]) -> String {
        var rows: [[TextBox]] = []
        for box in boxes.sorted(by: { $0.y + $0.height / 2 < $1.y + $1.height / 2 }) {
            let middle = box.y + box.height / 2
            if let last = rows.last?.first, abs(last.y + last.height / 2 - middle) < min(last.height, box.height) / 2 {
                rows[rows.count - 1].append(box)
            } else {
                rows.append([box])
            }
        }
        return rows
            .map { $0.sorted { $0.x < $1.x }.map(\.text).joined(separator: " ") }
            .joined(separator: "\n")
    }
}
