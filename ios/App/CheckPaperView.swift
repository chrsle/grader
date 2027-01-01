import GraderCore
import SwiftUI

/// Photograph one paper, look over what was read, and send the text to be checked.
struct CheckPaperView: View {
    let keyID: UUID
    let onChecked: (Paper) -> Void

    private enum Ask: Identifiable {
        case permission, plus
        var id: Self { self }
    }

    @Environment(GraderModel.self) private var grader
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var work = ""
    @State private var isChecking = false
    @State private var failure: CheckError?
    @State private var ask: Ask?
    /// The person said yes on the sheet that is closing.
    @State private var saidYes = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PageButtons(sample: ["1. 7", "2. 60", "3. 22", "4. 8", "5. 0.7"]) { text in
                        work = work.trimmed.isEmpty ? text : "\(work)\n\(text)"
                    }
                } header: {
                    Text("Photograph the paper")
                } footer: {
                    Text("Cover the student's name first. Photos stay on this iPhone.")
                }
                Section {
                    TextEditor(text: $work)
                        .frame(minHeight: 160)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .accessibilityLabel("Text to check")
                } header: {
                    Text("What will be checked")
                } footer: {
                    Text("Fix anything that was read wrong, and delete any names. You can also type the answers, like 1. 12")
                }
                Section {
                    Button { start() } label: {
                        if isChecking {
                            HStack(spacing: 10) {
                                ProgressView().tint(.white)
                                Text("Checking…")
                            }
                        } else {
                            Text("Check This Paper")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(work.trimmed.isEmpty)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } footer: {
                    Text(grader.allowanceText(isSubscribed: store.isSubscribed))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }
                if let failure {
                    Section {
                        Text(failure.message).foregroundStyle(Theme.red)
                        if failure == .appNotVerified {
                            Button("Confirm with the App Store") {
                                Task { if await store.confirmApp() { start() } }
                            }
                        }
                    }
                }
            }
            .disabled(isChecking)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Check a paper")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(isChecking || !work.isEmpty)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(isChecking)
                }
            }
            .sheet(item: $ask) {
                if saidYes { start() }
                saidYes = false
            } content: { ask in
                switch ask {
                case .permission:
                    ConsentView { allowed in
                        if allowed { grader.update { $0.mayUseAI = true } }
                        saidYes = allowed
                        self.ask = nil
                    }
                case .plus:
                    PaywallView { saidYes = true }
                }
            }
        }
    }

    private func start() {
        failure = nil
        switch grader.nextStep(isSubscribed: store.isSubscribed) {
        case .askPermission: ask = .permission
        case .offerPlus: ask = .plus
        case .check: Task { await check() }
        }
    }

    private func check() async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        do throws(CheckError) {
            let paper = try await grader.check(work, key: keyID)
            dismiss()
            onChecked(paper)
        } catch {
            failure = error
            if case .allowanceUsed = error, !store.isSubscribed { ask = .plus }
        }
    }
}

/// Asked once, before anything about a student's work is sent.
struct ConsentView: View {
    let answer: (Bool) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("May Grader send this to OpenAI?")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                Label("To check a paper, Grader sends the text you just looked over and your answer key to our server, which passes them to OpenAI, an AI company.", systemImage: "paperplane")
                Label("This is a student's work. Cover names before you take a photo, and delete any that are in the text.", systemImage: "person.crop.circle.badge.xmark")
                Label("Photos are never sent, and we don't keep the text. OpenAI says it deletes its copy within 30 days unless the law or a safety investigation requires longer, and doesn't train its AI on it.", systemImage: "clock")
                Label("AI can get marks wrong. You can change every one.", systemImage: "exclamationmark.triangle")
                Label("Grader remembers your answer. Change it any time in Settings.", systemImage: "gearshape")
                Link("Privacy policy", destination: Links.privacy)
            }
            .padding(24)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 14) {
                Button("Allow") { answer(true) }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Not Now") { answer(false) }
                    .font(.headline)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(.bar)
        }
    }
}
