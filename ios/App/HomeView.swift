import GraderCore
import SwiftUI

enum Screen: Hashable {
    case key(UUID)
    case paper(UUID, key: UUID)
}

struct HomeView: View {
    @Environment(GraderModel.self) private var grader
    @Environment(Store.self) private var store
    @State private var path: [Screen] = []
    @State private var isAddingKey = false
    @State private var isShowingSettings = false

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if grader.isLocked {
                    ContentUnavailableView {
                        Label("Your saved work couldn't be opened", systemImage: "lock")
                    } description: {
                        Text("Nothing has been changed or deleted. Restart your iPhone if this keeps happening.")
                    } actions: {
                        Button("Try Again") { grader.open() }
                    }
                } else {
                    list
                }
            }
            .navigationTitle("Grader")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { isShowingSettings = true } label: { Label("Settings", systemImage: "gearshape") }
                }
            }
            .navigationDestination(for: Screen.self) { screen in
                switch screen {
                case .key(let id): KeyView(id: id, path: $path)
                case .paper(let id, let key): PaperView(id: id, keyID: key)
                }
            }
        }
        .sheet(isPresented: $isAddingKey) {
            KeyEditorView(key: AnswerKey(name: "", questions: [])) { path = [.key($0.id)] }
        }
        .sheet(isPresented: $isShowingSettings) { SettingsView() }
    }

    private var list: some View {
        List {
            if grader.library.keys.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Check a stack of math papers")
                            .font(.title2.bold())
                            .accessibilityAddTraits(.isHeader)
                        Label("Photograph your answer key, and look over what was read.", systemImage: "1.circle.fill")
                        Label("Photograph a paper. Its text is checked against the key.", systemImage: "2.circle.fill")
                        Label("Go through the marks. AI can be wrong, so you have the last word.", systemImage: "3.circle.fill")
                    }
                    .padding(.vertical, 8)
                }
            } else {
                Section("Answer keys") {
                    ForEach(grader.library.keys) { key in
                        NavigationLink(value: Screen.key(key.id)) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(key.title).font(.headline)
                                Text("\(count(key.questions.count, "question")) · \(count(key.papers.count, "paper"))")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            Section {
                Button("New Answer Key") { isAddingKey = true }
                    .buttonStyle(PrimaryButtonStyle())
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } footer: {
                Text(grader.saveFailed
                    ? "Your last change couldn't be saved. Check that your iPhone has free space."
                    : grader.allowanceText(isSubscribed: store.isSubscribed))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
        }
    }
}

/// "1 question", "5 questions"
func count(_ number: Int, _ noun: String) -> String {
    "\(number) \(noun)\(number == 1 ? "" : "s")"
}

extension AnswerKey {
    var title: String { name.trimmed.isEmpty ? "Untitled key" : name.trimmed }
}
