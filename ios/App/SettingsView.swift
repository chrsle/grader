import GraderCore
import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(GraderModel.self) private var grader
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var isShowingPaywall = false
    @State private var isManagingSubscription = false
    @State private var isDeleting = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Checks") {
                    Text(grader.allowanceText(isSubscribed: store.isSubscribed))
                    if store.isSubscribed {
                        Button("Manage Subscription") { isManagingSubscription = true }
                    } else {
                        Button("Get Grader Plus") { isShowingPaywall = true }
                    }
                    Button("Restore Purchases") { Task { await store.restore() } }
                        .disabled(store.isWorking)
                    if let message = store.message {
                        Text(message).foregroundStyle(.secondary)
                    }
                }
                marking
                Section {
                    if grader.library.mayUseAI {
                        LabeledContent("Sending papers to OpenAI", value: "Allowed")
                        Button("Withdraw Permission", role: .destructive) { grader.update { $0.mayUseAI = false } }
                    } else {
                        Text("Not allowed. Grader will ask before your next check.")
                    }
                } header: {
                    Text("AI")
                } footer: {
                    Text("Without permission, nothing is sent and papers can't be checked. Your keys and results stay as they are.")
                }
                Section {
                    Button("Delete Everything", role: .destructive) { isDeleting = true }
                } footer: {
                    Text(grader.saveFailed
                        ? "That didn't work. Restart your iPhone and try again."
                        : "Keys and results are kept on this iPhone and in your own iPhone backup, not on our server.")
                }
                Section {
                    Link("Contact support", destination: Links.support)
                    Link("Privacy policy", destination: Links.privacy)
                    Link("Terms of use", destination: Links.terms)
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { store.clearMessage() }
            .sheet(isPresented: $isShowingPaywall) { PaywallView() }
            .manageSubscriptionsSheet(isPresented: $isManagingSubscription)
            .confirmationDialog("Delete every key and paper?", isPresented: $isDeleting, titleVisibility: .visible) {
                Button("Delete Everything", role: .destructive) { grader.deleteEverything() }
            } message: {
                Text("This also resets your grading options and the AI permission. It doesn't cancel a subscription. It can't be undone.")
            }
        }
    }

    @ViewBuilder private var marking: some View {
        @Bindable var grader = grader
        Section {
            Picker("Grades", selection: $grader.rubric.gradeScale) {
                ForEach(GradeScale.allCases, id: \.self) { Text($0.title) }
            }
            if grader.rubric.gradeScale == .passfail {
                Stepper("Pass at \(grader.rubric.passingScore)%", value: $grader.rubric.passingScore, in: 5...100, step: 5)
            }
            Toggle("Give credit for partly right", isOn: $grader.rubric.allowPartialCredit)
            if grader.rubric.allowPartialCredit {
                Stepper("Partly right earns \(grader.rubric.partialCreditPercentage)%", value: $grader.rubric.partialCreditPercentage, in: 5...95, step: 5)
            }
        } header: {
            Text("Grading")
        } footer: {
            Text("Applies to every paper, including ones already checked.")
        }
    }
}

private extension GradeScale {
    var title: String {
        switch self {
        case .standard: "A to F"
        case .plusminus: "A+ to F"
        case .passfail: "Pass or fail"
        case .percentage: "Percentage only"
        }
    }
}
