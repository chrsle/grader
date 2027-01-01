import Foundation
import Testing
@testable import GraderCore

private func answer(_ number: String, _ mark: Mark, needsReview: Bool = false) -> CheckedAnswer {
    CheckedAnswer(questionNumber: number, mark: mark, needsReview: needsReview)
}

@Test func saysWhatAKeyStillNeeds() {
    func problem(_ questions: KeyQuestion...) -> String? { AnswerKey(name: "", questions: questions).problem }
    #expect(problem() == "Add at least one question.")
    #expect(problem(KeyQuestion(number: "1", answer: " ")) == "Question 1 needs an answer.")
    #expect(problem(KeyQuestion(number: "", answer: "4")) == "Every question needs a number.")
    #expect(problem(KeyQuestion(number: "1", answer: "4"), KeyQuestion(number: " 1", answer: "5")) == "Question 1 is there twice.")
    #expect(problem(KeyQuestion(number: "1", answer: "4")) == nil)
    let long = AnswerKey(name: "", questions: (1...51).map { KeyQuestion(number: String($0), answer: "4") })
    #expect(long.problem == "A key can have up to 50 questions.")
}

@Test func neverReusesAPaperNumber() {
    var key = AnswerKey(name: "Quiz", questions: [])
    let now = Date()
    _ = key.add([], at: now)
    let second = key.add([], at: now)
    key.papers.removeAll { $0.id == second.id }
    #expect(key.add([], at: now).title == "Paper 3")
}

@Test func theTeachersMarkWins() {
    var key = AnswerKey(name: "Quiz", questions: [])
    let paper = key.add([answer("1", .incorrect, needsReview: true)], at: Date())
    var library = Library()
    library.save(key)
    #expect(Scoring.score(paper.answers, rubric: library.rubric).unreviewed == 1)
    library.setMark(.correct, answer: paper.answers[0].id, paper: paper.id, key: key.id)
    let after = Scoring.score(library.keys[0].papers[0].answers, rubric: library.rubric)
    #expect(after.percentage == 100 && after.unreviewed == 0)
}

@Test func keepsTheLibraryBetweenLaunches() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = LibraryFile(url: folder.appending(path: "library.json"))
    #expect(try file.load() == Library())

    var library = Library()
    library.save(AnswerKey(name: "Quiz", questions: [KeyQuestion(number: "1", answer: "4")]))
    library.rubric.passingScore = 70
    try file.save(library)
    #expect(try file.load() == library)

    // A damaged file is set aside, so a later save can't destroy it.
    try Data("{".utf8).write(to: file.url)
    #expect(try file.load() == Library())
    let aside = file.url.appendingPathExtension("unreadable")
    #expect(try Data(contentsOf: aside) == Data("{".utf8))

    try file.save(library)
    try file.delete()
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty, "deleting everything leaves nothing behind")
}

@Test func exportsMarksForASpreadsheet() {
    var key = AnswerKey(name: "Quiz", questions: [])
    _ = key.add([answer("1", .correct), answer("2", .partial)], at: Date())
    _ = key.add([answer("1", .incorrect), answer("3", .incorrect, needsReview: true)], at: Date())
    #expect(CSV.export(key, rubric: Rubric()) == """
    "Paper","Points","Points possible","Percentage","Grade","Q1","Q2","Q3"
    "Paper 1","1.5","2","75%","C","correct","partial",""
    "Paper 2","0","2","0%","F","incorrect","","not marked"

    """)
}

@Test func putsPiecesOfAPageBackInOrder() {
    let boxes = [
        TextBox(text: "15", x: 0.3, y: 0.21, height: 0.04),
        TextBox(text: "1.", x: 0.1, y: 0.10, height: 0.04),
        TextBox(text: "2.", x: 0.1, y: 0.20, height: 0.04),
        TextBox(text: "3 + 4 = 7", x: 0.2, y: 0.105, height: 0.05),
    ]
    #expect(TextRows.join(boxes) == "1. 3 + 4 = 7\n2. 15")
    #expect(TextRows.join([]) == "")
}
