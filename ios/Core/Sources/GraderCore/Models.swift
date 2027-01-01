import Foundation

/// What the app offers, from shared/app-plan.json: the same file the server enforces.
public struct AppPlan: Codable, Equatable, Sendable {
    public let bundleId: String
    /// The best value first: the app offers them in this order.
    public let subscriptionProductIds: [String]
    public let freeChecksPerMonth: Int
    public let plusChecksPerMonth: Int
}

public struct KeyQuestion: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID()
    public var number: String
    public var text: String
    public var answer: String
    public var points: Int

    public init(number: String, text: String = "", answer: String = "", points: Int = 1) {
        self.number = number
        self.text = text
        self.answer = answer
        self.points = points
    }
}

public enum Mark: String, Codable, CaseIterable, Sendable {
    case correct, partial, incorrect
}

public struct CheckedAnswer: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID()
    public var questionNumber: String
    public var text: String
    public var studentAnswer: String
    public var correctAnswer: String
    public var explanation: String
    public var points: Int
    /// The teacher's word is final: changing this is the last step of every check.
    public var mark: Mark
    /// The checker skipped this question, so its mark means nothing until the teacher sets it.
    public var needsReview: Bool

    public init(
        questionNumber: String, text: String = "", studentAnswer: String = "", correctAnswer: String = "",
        explanation: String = "", points: Int = 1, mark: Mark, needsReview: Bool = false
    ) {
        self.questionNumber = questionNumber
        self.text = text
        self.studentAnswer = studentAnswer
        self.correctAnswer = correctAnswer
        self.explanation = explanation
        self.points = points
        self.mark = mark
        self.needsReview = needsReview
    }
}

/// One checked paper. It has a number instead of a student's name, on purpose.
public struct Paper: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID()
    public var number: Int
    public var checkedAt: Date
    public var answers: [CheckedAnswer]

    public init(number: Int, checkedAt: Date, answers: [CheckedAnswer]) {
        self.number = number
        self.checkedAt = checkedAt
        self.answers = answers
    }

    public var title: String { "Paper \(number)" }
}

public struct AnswerKey: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID()
    public var name: String
    public var questions: [KeyQuestion]
    public var papers: [Paper] = []
    /// Keeps counting when papers are deleted, so a number never means two papers.
    public var lastPaperNumber = 0

    public init(name: String, questions: [KeyQuestion]) {
        self.name = name
        self.questions = questions
    }

    public static let maxQuestions = 50

    /// What to fix before this key can be used, or nil when it's ready. The server has the same rules.
    public var problem: String? {
        if questions.isEmpty { return "Add at least one question." }
        if questions.count > Self.maxQuestions { return "A key can have up to \(Self.maxQuestions) questions." }
        var seen = Set<String>()
        for question in questions {
            let number = question.number.trimmed
            if number.isEmpty { return "Every question needs a number." }
            if !seen.insert(number).inserted { return "Question \(number) is there twice." }
            if question.answer.trimmed.isEmpty { return "Question \(number) needs an answer." }
        }
        return nil
    }

    public mutating func add(_ answers: [CheckedAnswer], at date: Date) -> Paper {
        lastPaperNumber += 1
        let paper = Paper(number: lastPaperNumber, checkedAt: date, answers: answers)
        papers.append(paper)
        return paper
    }
}

extension String {
    public var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
