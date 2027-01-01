import Foundation

/// Everything the app keeps: on this iPhone only.
public struct Library: Codable, Equatable, Sendable {
    public var keys: [AnswerKey] = []
    public var rubric = Rubric()
    /// The person tapped Allow on the screen that names OpenAI. Nothing is sent without it.
    public var mayUseAI = false
    /// The server's last word on how many checks are left.
    public var allowance: Allowance?

    public init() {}

    /// Adds a new key at the top, or updates the one with the same id.
    public mutating func save(_ key: AnswerKey) {
        if let index = keys.firstIndex(where: { $0.id == key.id }) {
            keys[index] = key
        } else {
            keys.insert(key, at: 0)
        }
    }

    public mutating func setMark(_ mark: Mark, answer: UUID, paper: UUID, key: UUID) {
        guard let k = keys.firstIndex(where: { $0.id == key }),
              let p = keys[k].papers.firstIndex(where: { $0.id == paper }),
              let a = keys[k].papers[p].answers.firstIndex(where: { $0.id == answer }) else { return }
        keys[k].papers[p].answers[a].mark = mark
        keys[k].papers[p].answers[a].needsReview = false
    }
}

public struct LibraryFile: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// Throws when there is a file that can't be opened, such as before the phone's first
    /// unlock: that must not look like an empty library, or the next save would replace it.
    /// A file that opens but makes no sense is set aside.
    public func load() throws -> Library {
        guard FileManager.default.fileExists(atPath: url.path) else { return Library() }
        let data = try Data(contentsOf: url)
        do {
            return try JSONDecoder().decode(Library.self, from: data)
        } catch {
            let aside = url.appendingPathExtension("unreadable")
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: url, to: aside)
            return Library()
        }
    }

    public func save(_ library: Library) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(library).write(to: url, options: .atomic)
    }

    public func delete() throws {
        for file in [url, url.appendingPathExtension("unreadable")] where FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
    }
}

public enum CSV {
    /// One row per paper, one column per question, for a spreadsheet.
    public static func export(_ key: AnswerKey, rubric: Rubric) -> String {
        let numbers = key.papers.flatMap { $0.answers.map(\.questionNumber) }.reduce(into: [String]()) { list, number in
            if !list.contains(number) { list.append(number) }
        }
        var rows = [["Paper", "Points", "Points possible", "Percentage", "Grade"] + numbers.map { "Q\($0)" }]
        for paper in key.papers {
            let score = Scoring.score(paper.answers, rubric: rubric)
            rows.append(
                [paper.title, score.earned.pointsText, score.possible.pointsText, "\(score.percentage.pointsText)%",
                 Scoring.grade(score.percentage, rubric: rubric)]
                    + numbers.map { number in
                        guard let answer = paper.answers.first(where: { $0.questionNumber == number }) else { return "" }
                        return answer.needsReview ? "not marked" : answer.mark.rawValue
                    }
            )
        }
        return rows.map { $0.map(cell).joined(separator: ",") }.joined(separator: "\n") + "\n"
    }

    private static func cell(_ text: String) -> String {
        // A leading apostrophe stops spreadsheets running "=..." as a formula.
        let safe = text.hasPrefix("=") || text.hasPrefix("@") ? "'\(text)" : text
        return "\"\(safe.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}
