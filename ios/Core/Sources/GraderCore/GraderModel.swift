import Foundation
import Observation

/// The app's state: what is saved on this iPhone, and the one thing that leaves it.
@MainActor
@Observable
public final class GraderModel {
    public private(set) var library = Library()
    /// The saved file is there but can't be opened. Nothing is saved over it.
    public private(set) var isLocked = false
    /// The last change couldn't be saved, for example because the iPhone is full.
    public private(set) var saveFailed = false

    public let plan: AppPlan
    @ObservationIgnored private let file: LibraryFile
    @ObservationIgnored private let client: CheckClient
    @ObservationIgnored private let proof: @MainActor () async throws -> AppStoreProof

    /// - Parameter proof: Apple's signed proof of this download and subscription, asked for before every check.
    public init(plan: AppPlan, file: LibraryFile, client: CheckClient, proof: @escaping @MainActor () async throws -> AppStoreProof) {
        self.plan = plan
        self.file = file
        self.client = client
        self.proof = proof
        open()
    }

    public func open() {
        do {
            library = try file.load()
            isLocked = false
        } catch {
            isLocked = true
        }
    }

    public func update(_ change: (inout Library) -> Void) {
        guard !isLocked else { return }
        change(&library)
        do {
            try file.save(library)
            saveFailed = false
        } catch {
            saveFailed = true
        }
    }

    /// How marks become grades, for every paper.
    public var rubric: Rubric {
        get { library.rubric }
        set { update { $0.rubric = newValue } }
    }

    public func key(_ id: UUID) -> AnswerKey? { library.keys.first { $0.id == id } }

    public func paper(_ id: UUID, key: UUID) -> Paper? { self.key(key)?.papers.first { $0.id == id } }

    public func nextStep(isSubscribed: Bool, now: Date = .now) -> NextStep {
        .decide(mayUseAI: library.mayUseAI, isSubscribed: isSubscribed, allowance: library.allowance, now: now)
    }

    /// Sends a paper's text and its key to be checked, and saves the result as a new paper.
    public func check(_ work: String, key id: UUID, now: Date = .now) async throws(CheckError) -> Paper {
        guard library.mayUseAI else { throw .notAllowed }
        guard let key = key(id) else { throw .unreadable }
        let signed: AppStoreProof
        do { signed = try await proof() } catch { throw .appNotVerified }
        // Permission can be withdrawn while the App Store answers.
        guard library.mayUseAI else { throw .notAllowed }

        let checked: CheckedPaper
        do {
            checked = try await client.check(work, against: key.questions, proof: signed)
        } catch {
            if case .allowanceUsed(let allowance) = error { update { $0.allowance = allowance } }
            throw error
        }
        var paper: Paper?
        update { library in
            library.allowance = checked.allowance
            guard let index = library.keys.firstIndex(where: { $0.id == id }) else { return }
            paper = library.keys[index].add(checked.answers, at: now)
        }
        guard let paper else { throw .unreadable }
        return paper
    }

    /// Everything on this iPhone, including the permission: the app asks again next time.
    public func deleteEverything() {
        do {
            try file.delete()
            library = Library()
            isLocked = false
            saveFailed = false
        } catch {
            saveFailed = true
        }
    }

    public func allowanceText(isSubscribed: Bool, now: Date = .now) -> String {
        let limit = (isSubscribed ? plan.plusChecksPerMonth : plan.freeChecksPerMonth).formatted(.number.locale(Locale(identifier: "en_US")))
        // An old count, or one from before subscribing, says nothing about now.
        guard let allowance = library.allowance, allowance.resetsAt > now, (allowance.plan == "plus") == isSubscribed else {
            return isSubscribed ? "\(limit) checks a month with Grader Plus." : "\(limit) free checks a month."
        }
        return "\(allowance.left.formatted(.number.locale(Locale(identifier: "en_US")))) of \(limit) checks left this month."
    }
}
