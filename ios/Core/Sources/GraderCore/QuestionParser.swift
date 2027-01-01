import Foundation

/// Reads numbered questions and answers out of plain text. The website has the same rules
/// (src/utils/questions.js), and both are tested against shared/question-cases.json.
public enum QuestionParser {
    public static func parse(_ text: String) -> [KeyQuestion] {
        // "Answer: 4" or "Ans: 4", on its own line or after the question.
        let answerPattern = /(?:^|\s)ans(?:wer)?\s*[:=]\s*(.*)$/.ignoresCase()
        var questions: [KeyQuestion] = []
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmed
            if line.isEmpty { continue }
            var rest = line
            if let start = startOfQuestion(line, after: questions.last?.number) {
                questions.append(KeyQuestion(number: start.number))
                rest = String(start.rest)
            }
            guard var question = questions.popLast() else { continue }
            var words = rest
            if let answer = rest.firstMatch(of: answerPattern) {
                question.answer = String(answer.1).trimmed
                words = String(rest[..<answer.range.lowerBound])
            }
            words = words.trimmed
            if !words.isEmpty { question.text = question.text.isEmpty ? words : "\(question.text) \(words)" }
            questions.append(question)
        }
        return questions.map(fillAnswer)
    }

    /// The same text with a space after each question's number, so "1.7" isn't taken for a decimal when a
    /// person looks it over. `earlier` is the text it follows, which says which number comes next.
    public static func spaced(_ text: String, after earlier: String = "") -> String {
        var number = parse(earlier).last?.number
        return text.components(separatedBy: .newlines).map { raw in
            let line = raw.trimmed
            guard let start = startOfQuestion(line, after: number) else { return raw }
            number = start.number
            return start.rest.isEmpty ? line : "\(String(line[..<start.rest.startIndex]).trimmed) \(start.rest)"
        }.joined(separator: "\n")
    }

    /// "1.", "1)", "Q1:", "Question 1:", "Problem 1)", "#1."
    ///
    /// Photo reading often loses the space in "2. 3 + 4". So "2.3" starts question 2 when
    /// question 2 is next, and is a decimal anywhere else.
    private static func startOfQuestion(_ line: String, after previous: String?) -> (number: String, rest: Substring)? {
        let pattern = /^(?:Q(?:uestion)?\s*|Problem\s*|#)?([0-9]{1,3})(?:[):]|\.(?=([0-9]?)))\s*(.*)$/.ignoresCase()
        guard let match = line.firstMatch(of: pattern), let number = Int(match.1) else { return nil }
        let digitAfterDot = match.2.map { !$0.isEmpty } ?? false
        if digitAfterDot, number != (previous.flatMap { Int($0) } ?? 0) + 1 { return nil }
        return (String(number), match.3)
    }

    /// Keys often give only the answers ("1. 12") or finish the sum ("1. 3 + 4 = 7").
    /// "Solve x + 4 = 7" is a question, so letters on the left mean there is no answer yet.
    private static func fillAnswer(_ question: KeyQuestion) -> KeyQuestion {
        var question = question
        guard question.answer.isEmpty else { return question }
        if isNumber(question.text) {
            question.answer = question.text
            question.text = ""
        } else if let equals = question.text.lastIndex(of: "=") {
            let left = String(question.text[..<equals]).trimmed
            let right = String(question.text[question.text.index(after: equals)...]).trimmed
            if isSum(left), isNumber(right) {
                question.text = "\(evenlySpaced(left)) ="
                question.answer = right
            }
        }
        return question
    }

    /// Photo reading can drop one of the spaces in "48 / 6". A symbol with none, as in "3/4", stays as it is.
    private static func evenlySpaced(_ sum: String) -> String {
        sum.replacing(/([0-9)%])(?:\s+([+\-−×*÷\/xX])\s*|([+\-−×*÷\/xX])\s+)(?=[0-9(.])/) { "\($0.1) \($0.2 ?? $0.3 ?? "") " }
    }

    private static func isNumber(_ text: String) -> Bool {
        text.wholeMatch(of: /-?[0-9][0-9.,\/]*%?/) != nil
    }

    private static func isSum(_ text: String) -> Bool {
        let times = text.replacing(/([0-9])\s*[xX]\s*(?=[0-9])/) { "\($0.1)*" }
        return times.wholeMatch(of: /[0-9\s+\-−×*÷\/().,%^]+/) != nil
    }
}
