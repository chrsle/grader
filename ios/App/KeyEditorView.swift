import GraderCore
import SwiftUI

/// Makes or changes an answer key. Every answer can be corrected before it's used.
struct KeyEditorView: View {
    @State var key: AnswerKey
    let onSave: (AnswerKey) -> Void

    @Environment(GraderModel.self) private var grader
    @Environment(\.dismiss) private var dismiss
    @State private var foundNothing = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Fractions quiz", text: $key.name)
                        .accessibilityLabel("Name")
                }
                Section {
                    PageButtons(sample: ["1. 3 + 4 = 7", "2. 12 x 5 = 60", "3. 9 + 14 = 23", "4. 48 / 6 = 8", "5. 1.5 + 2.25 = 3.75"]) { text in
                        let found = QuestionParser.parse(text)
                        foundNothing = found.isEmpty
                        key.questions += found
                    }
                    if foundNothing {
                        Text("No numbered questions were found. Number them like 1. or 1), or add them below.")
                            .foregroundStyle(Theme.red)
                    }
                } header: {
                    Text("Photograph the key")
                } footer: {
                    Text("Print or write neatly, one question to a line, like 1. 3 + 4 = 7. Photos stay on this iPhone.")
                }
                Section {
                    ForEach($key.questions) { $question in QuestionRow(question: $question) }
                        .onDelete { key.questions.remove(atOffsets: $0) }
                    Button { addQuestion() } label: { Label("Add a question", systemImage: "plus") }
                } header: {
                    Text("Questions and answers")
                } footer: {
                    if !key.questions.isEmpty {
                        Text(key.problem ?? "Check every answer. Papers are marked against exactly what is here.")
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(key.papers.isEmpty ? "Answer key" : "Edit key")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        grader.update { $0.save(key) }
                        dismiss()
                        onSave(key)
                    }
                    .disabled(key.problem != nil)
                }
            }
        }
    }

    private func addQuestion() {
        let next = (key.questions.compactMap { Int($0.number.trimmed) }.max() ?? 0) + 1
        key.questions.append(KeyQuestion(number: String(next)))
    }
}

private struct QuestionRow: View {
    @Binding var question: KeyQuestion

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Field(name: "Number", prompt: "1", spoken: "Question number", text: $question.number)
                .keyboardType(.numbersAndPunctuation)
            Field(name: "Question", prompt: "Optional", spoken: "Question \(question.number)", text: $question.text, axis: .vertical)
            Field(name: "Answer", prompt: "Needed", spoken: "Answer to question \(question.number)", text: $question.answer)
                .fontWeight(.semibold)
            Stepper(count(question.points, "point"), value: $question.points, in: 1...100)
                .accessibilityLabel("Points for question \(question.number)")
                .accessibilityValue(count(question.points, "point"))
        }
        .multilineTextAlignment(.trailing)
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        .padding(.vertical, 4)
    }
}

/// A field with its name beside it. Not LabeledContent: inside one, the spoken label that
/// says which question this is couldn't be found.
private struct Field: View {
    let name: String
    let prompt: String
    let spoken: String
    @Binding var text: String
    var axis = Axis.horizontal

    var body: some View {
        HStack(spacing: 12) {
            Text(name).fontWeight(.regular).accessibilityHidden(true)
            TextField(prompt, text: $text, axis: axis).accessibilityLabel(spoken)
        }
    }
}
