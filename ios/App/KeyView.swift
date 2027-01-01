import CoreTransferable
import GraderCore
import SwiftUI

/// One answer key and the papers checked against it.
struct KeyView: View {
    let id: UUID
    @Binding var path: [Screen]

    @Environment(GraderModel.self) private var grader
    @State private var isChecking = false
    @State private var isEditing = false
    @State private var isDeleting = false

    var body: some View {
        if let key = grader.key(id) {
            List {
                Section {
                    Button("Check a Paper") { isChecking = true }
                        .buttonStyle(PrimaryButtonStyle())
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                if !key.papers.isEmpty {
                    Section {
                        ForEach(key.papers.reversed()) { paper in
                            NavigationLink(value: Screen.paper(paper.id, key: key.id)) { PaperRow(paper: paper, rubric: grader.rubric) }
                        }
                    } header: {
                        Text("Papers")
                    } footer: {
                        Text("Papers have numbers instead of names, so no student is named in the app. Write the number on the paper to match them up.")
                    }
                }
                Section("Key") {
                    ForEach(key.questions) { question in
                        LabeledContent {
                            Text(question.answer).fontWeight(.semibold)
                        } label: {
                            Text("\(question.number). \(question.text)")
                        }
                    }
                }
            }
            .navigationTitle(key.title)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { isEditing = true } label: { Label("Edit key", systemImage: "pencil") }
                        if !key.papers.isEmpty {
                            ShareLink(item: MarksFile(csv: CSV.export(key, rubric: grader.rubric)), preview: SharePreview("Marks for \(key.title)")) {
                                Label("Share marks as a spreadsheet", systemImage: "square.and.arrow.up")
                            }
                        }
                        Button(role: .destructive) { isDeleting = true } label: { Label("Delete key and papers", systemImage: "trash") }
                    } label: {
                        Label("More", systemImage: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $isChecking) {
                CheckPaperView(keyID: key.id) { path.append(.paper($0.id, key: key.id)) }
            }
            .sheet(isPresented: $isEditing) { KeyEditorView(key: key) { _ in } }
            .confirmationDialog("Delete this key and its papers?", isPresented: $isDeleting, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    path = []
                    grader.update { $0.keys.removeAll { $0.id == id } }
                }
            } message: {
                Text("They are only on this iPhone, so this can't be undone.")
            }
        }
    }
}

private struct PaperRow: View {
    let paper: Paper
    let rubric: Rubric

    var body: some View {
        let score = Scoring.score(paper.answers, rubric: rubric)
        LabeledContent {
            VStack(alignment: .trailing) {
                Text("\(score.percentage.pointsText)%").font(.headline).foregroundStyle(.primary)
                if score.unreviewed > 0 {
                    Text("\(score.unreviewed) to mark").font(.caption).foregroundStyle(Theme.amber)
                } else {
                    Text(Scoring.grade(score.percentage, rubric: rubric)).font(.caption)
                }
            }
        } label: {
            Text(paper.title)
            Text(paper.checkedAt, format: .dateTime.month().day().hour().minute())
        }
        .accessibilityElement(children: .combine)
    }
}

/// A spreadsheet of marks, for the share sheet.
private struct MarksFile: Transferable {
    let csv: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { (file: MarksFile) in Data(file.csv.utf8) }
            .suggestedFileName("marks.csv")
    }
}
