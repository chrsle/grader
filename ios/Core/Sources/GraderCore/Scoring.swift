import Foundation

public enum GradeScale: String, Codable, CaseIterable, Sendable {
    case standard, plusminus, passfail, percentage
}

public struct Rubric: Codable, Equatable, Sendable {
    public var gradeScale = GradeScale.standard
    public var passingScore = 60
    public var allowPartialCredit = true
    public var partialCreditPercentage = 50

    public init() {}
}

public struct Score: Equatable, Sendable {
    public let earned: Double
    public let possible: Double
    public let percentage: Double
    /// Questions the teacher still has to mark.
    public let unreviewed: Int
}

/// How marks become a score. The website has the same rules (src/utils/scoring.js), and
/// both are tested against shared/scoring-cases.json.
public enum Scoring {
    public static func score(_ answers: [CheckedAnswer], rubric: Rubric) -> Score {
        let partialShare = rubric.allowPartialCredit ? Double(rubric.partialCreditPercentage) / 100 : 0
        var earned = 0.0
        var possible = 0.0
        for answer in answers {
            let points = Double(answer.points)
            possible += points
            switch answer.mark {
            case .correct: earned += points
            case .partial: earned += points * partialShare
            case .incorrect: break
            }
        }
        return Score(
            earned: rounded(earned), possible: rounded(possible),
            percentage: possible > 0 ? rounded(earned / possible * 100) : 0,
            unreviewed: answers.filter(\.needsReview).count
        )
    }

    /// Empty when the teacher chose percentages only.
    public static func grade(_ percentage: Double, rubric: Rubric) -> String {
        switch rubric.gradeScale {
        case .percentage:
            return ""
        case .passfail:
            return percentage >= Double(rubric.passingScore) ? "Pass" : "Fail"
        case .standard:
            return letter(percentage)
        case .plusminus:
            let letter = letter(percentage)
            if letter == "F" { return letter }
            if percentage >= 100 { return "A+" }
            let ones = percentage.truncatingRemainder(dividingBy: 10)
            return letter + (ones >= 7 ? "+" : ones < 3 ? "-" : "")
        }
    }

    private static func letter(_ percentage: Double) -> String {
        switch percentage {
        case 90...: "A"
        case 80...: "B"
        case 70...: "C"
        case 60...: "D"
        default: "F"
        }
    }

    private static func rounded(_ value: Double) -> Double { (value * 100).rounded() / 100 }
}

extension Double {
    /// "3", "2.5": points without a pointless ".0".
    public var pointsText: String { truncatingRemainder(dividingBy: 1) == 0 ? String(Int(self)) : String(self) }
}
