import GraderCore
import SwiftUI

/// One checked paper. Every mark can be changed.
struct PaperView: View {
    let id: UUID
    let keyID: UUID

    @Environment(GraderModel.self) private var grader
    @Environment(\.dismiss) private var dismiss
    @State private var isDeleting = false

    var body: some View {
        if let paper = grader.paper(id, key: keyID) {
            let rubric = grader.rubric
            let score = Scoring.score(paper.answers, rubric: rubric)
            List {
                Section {
                    VStack(spacing: 6) {
                        Text("\(score.percentage.pointsText)%")
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        Text(summary(score, rubric))
                        if score.unreviewed > 0 {
                            Text("\(count(score.unreviewed, "answer")) still to mark")
                                .foregroundStyle(Theme.amber)
                                .fontWeight(.semibold)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .accessibilityElement(children: .combine)
                } footer: {
                    Text("An AI suggested these marks, and it can be wrong. Tap a mark to change it. You decide the grade.")
                }
                ForEach(paper.answers) { answer in
                    Section { AnswerRow(answer: answer) { mark in
                        grader.update { $0.setMark(mark, answer: answer.id, paper: id, key: keyID) }
                    } }
                }
            }
            .listSectionSpacing(.compact)
            .navigationTitle(paper.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) { isDeleting = true } label: { Label("Delete paper", systemImage: "trash") }
                }
            }
            .confirmationDialog("Delete \(paper.title)?", isPresented: $isDeleting, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    dismiss()
                    grader.update { library in
                        guard let index = library.keys.firstIndex(where: { $0.id == keyID }) else { return }
                        library.keys[index].papers.removeAll { $0.id == id }
                    }
                }
            } message: {
                Text("It is only on this iPhone, so this can't be undone.")
            }
        }
    }

    private func summary(_ score: Score, _ rubric: Rubric) -> String {
        let points = "\(score.earned.pointsText) of \(score.possible.pointsText) points"
        let grade = Scoring.grade(score.percentage, rubric: rubric)
        return grade.isEmpty ? points : "\(points) · \(grade)"
    }
}

private struct AnswerRow: View {
    let answer: CheckedAnswer
    let setMark: (Mark) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(answer.questionNumber). \(answer.text)").font(.headline)
                Spacer()
                Menu {
                    ForEach(Mark.allCases, id: \.self) { mark in
                        Button { setMark(mark) } label: { Label(mark.title, systemImage: mark.symbol) }
                    }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Image(systemName: answer.needsReview ? "questionmark.circle.fill" : answer.mark.symbol)
                        Text(answer.needsReview ? "Mark it" : answer.mark.title)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(answer.needsReview ? Theme.amber : answer.mark.color)
                }
                .accessibilityLabel("Mark for question \(answer.questionNumber)")
                .accessibilityValue(answer.needsReview ? "Not marked yet" : answer.mark.title)
            }
            LabeledContent("Student", value: answer.studentAnswer)
            LabeledContent("Key", value: answer.correctAnswer)
            if !answer.explanation.isEmpty {
                Text(answer.explanation).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
