import Foundation
import Testing
@testable import GraderCore

/// The files in shared/ that the website and the server are tested against too.
enum Shared {
    static func load<T: Decodable>(_ name: String, as type: T.Type = T.self, file: String = #filePath) throws -> T {
        let root = URL(fileURLWithPath: file).pathComponents.dropLast(5).joined(separator: "/")
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: URL(fileURLWithPath: "\(root)/shared/\(name).json")))
    }
}

struct QuestionCase: Decodable {
    struct Question: Decodable, Equatable { let number, text, answer: String }
    let name, text: String
    let questions: [Question]
}

struct ScoringCase: Decodable {
    struct Answer: Decodable { let number: String; let verdict: Mark; let points: Int? }
    struct RubricChanges: Decodable {
        let gradeScale: GradeScale?
        let passingScore, partialCreditPercentage: Int?
        let allowPartialCredit: Bool?
    }
    let name: String
    let rubric: RubricChanges
    let answers: [Answer]
    let earned, possible, percentage: Double
    let grade: String
}

@Test func readsQuestionsLikeTheWebsite() throws {
    let cases = try Shared.load("question-cases", as: [QuestionCase].self)
    #expect(cases.count > 5)
    for c in cases {
        let questions = QuestionParser.parse(c.text).map { QuestionCase.Question(number: $0.number, text: $0.text, answer: $0.answer) }
        #expect(questions == c.questions, "\(c.name)")
    }
}

@Test func spacesTheNumbersOnAPaper() {
    #expect(QuestionParser.spaced("1.7\n2.60\n3)22\n4. 8\n5.3.7") == "1. 7\n2. 60\n3) 22\n4. 8\n5. 3.7")
    #expect(QuestionParser.spaced("6.12\n0.5", after: "4. 1\n5. 2") == "6. 12\n0.5", "a second page carries on")
    #expect(QuestionParser.spaced("2.5 apples") == "2.5 apples", "a decimal stays a decimal")
}

@Test func scoresLikeTheWebsite() throws {
    let cases = try Shared.load("scoring-cases", as: [ScoringCase].self)
    #expect(cases.count > 5)
    for c in cases {
        var rubric = Rubric()
        if let scale = c.rubric.gradeScale { rubric.gradeScale = scale }
        if let passing = c.rubric.passingScore { rubric.passingScore = passing }
        if let share = c.rubric.partialCreditPercentage { rubric.partialCreditPercentage = share }
        if let allow = c.rubric.allowPartialCredit { rubric.allowPartialCredit = allow }
        let answers = c.answers.map { CheckedAnswer(questionNumber: $0.number, points: $0.points ?? 1, mark: $0.verdict) }
        let score = Scoring.score(answers, rubric: rubric)
        #expect(score == Score(earned: c.earned, possible: c.possible, percentage: c.percentage, unreviewed: 0), "\(c.name)")
        #expect(Scoring.grade(score.percentage, rubric: rubric) == c.grade, "\(c.name)")
    }
}

@Test func thePlanMatchesTheProductsForSale() throws {
    let plan = try Shared.load("app-plan", as: AppPlan.self)
    #expect(plan.subscriptionProductIds == ["yearly", "monthly"].map { "\(plan.bundleId).plus.\($0)" })
    #expect(plan.freeChecksPerMonth > 0 && plan.freeChecksPerMonth < plan.plusChecksPerMonth)
}
