import Foundation
import Testing
@testable import GraderCore

@MainActor
struct ModelTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let key = AnswerKey(name: "Quiz", questions: [KeyQuestion(number: "1", text: "2 + 2", answer: "4"), KeyQuestion(number: "2", answer: "15")])
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func model(_ server: FakeServer, proof: @escaping @MainActor () async throws -> AppStoreProof = { AppStoreProof(appTransaction: "a", subscription: nil) }) throws -> GraderModel {
        let model = GraderModel(
            plan: try Shared.load("app-plan"), file: LibraryFile(url: folder.appending(path: "library.json")),
            client: CheckClient(baseURL: URL(string: "https://grader.test")!, transport: server), proof: proof
        )
        model.update { $0.save(key) }
        return model
    }

    @Test func sendsNothingWithoutPermission() async throws {
        let server = FakeServer(goodReply)
        let model = try model(server)
        await #expect(throws: CheckError.notAllowed) { try await model.check("1. 4", key: key.id) }
        #expect(server.requests.isEmpty)
        #expect(model.key(key.id)?.papers.isEmpty == true)
    }

    @Test func permissionWithdrawnMidwayStopsTheCheck() async throws {
        let server = FakeServer(goodReply)
        let (waiting, appStore) = AsyncStream.makeStream(of: Void.self)
        let model = try model(server) {
            for await _ in waiting { break }
            return AppStoreProof(appTransaction: "a", subscription: nil)
        }
        model.update { $0.mayUseAI = true }
        Task {
            model.update { $0.mayUseAI = false }
            appStore.yield()
        }
        await #expect(throws: CheckError.notAllowed) { try await model.check("1. 4", key: key.id) }
        #expect(server.requests.isEmpty)
    }

    /// Without a limit, the screen would stay on "Checking…" with no way out.
    @Test func anAppStoreThatNeverAnswersEndsTheCheck() async throws {
        let server = FakeServer(goodReply)
        let model = try model(server) {
            try await Task.sleep(for: .seconds(3600))
            return AppStoreProof(appTransaction: "late", subscription: nil)
        }
        model.update { $0.mayUseAI = true }
        await #expect(throws: CheckError.appStoreSilent) { try await model.check("1. 4", key: key.id, patience: .milliseconds(50)) }
        #expect(server.requests.isEmpty)
        #expect(model.key(key.id)?.papers.isEmpty == true)
    }

    @Test func aCheckedPaperIsSaved() async throws {
        let model = try model(FakeServer(goodReply))
        model.update { $0.mayUseAI = true }
        let paper = try await model.check("1. 4", key: key.id, now: now)
        #expect(paper.title == "Paper 1")
        #expect(model.paper(paper.id, key: key.id)?.answers.count == 2)
        #expect(try LibraryFile(url: folder.appending(path: "library.json")).load() == model.library)
        #expect(model.allowanceText(isSubscribed: false, now: now) == "19 of 20 checks left this month.")
    }

    @Test func aFailedCheckSavesNoPaper() async throws {
        let model = try model(FakeServer(#"{"error":"Down."}"#, status: 502))
        model.update { $0.mayUseAI = true }
        await #expect(throws: CheckError.refused("Down.")) { try await model.check("1. 4", key: key.id) }
        #expect(model.key(key.id)?.papers.isEmpty == true)
    }

    @Test func runningOutIsRememberedUntilNextMonth() async throws {
        let model = try model(FakeServer(Contract.json("refusal"), status: 402))
        model.update { $0.mayUseAI = true }
        _ = try? await model.check("1. 4", key: key.id)
        #expect(model.nextStep(isSubscribed: false, now: now) == .offerPlus)
        #expect(model.allowanceText(isSubscribed: false, now: now) == "0 of 20 checks left this month.")
        #expect(model.nextStep(isSubscribed: true, now: now) == .check)
        #expect(model.allowanceText(isSubscribed: true, now: now) == "1,000 checks a month with Grader Plus.")
        let february = Date(timeIntervalSince1970: 1_801_440_001)
        #expect(model.allowanceText(isSubscribed: false, now: february) == "20 free checks a month.")
    }

    @Test func aFileThatCannotBeOpenedIsLeftAlone() throws {
        // A folder in the file's place can't be read as a file, even by root.
        let blocked = folder.appending(path: "library.json")
        try FileManager.default.createDirectory(at: blocked.appending(path: "x"), withIntermediateDirectories: true)
        let model = try model(FakeServer())
        #expect(model.isLocked)
        #expect(model.library.keys.isEmpty, "changes wait until the file opens")
        #expect(FileManager.default.fileExists(atPath: blocked.appending(path: "x").path))
    }

    @Test func gradingOptionsAreSavedAsTheyChange() throws {
        let model = try model(FakeServer())
        model.rubric.gradeScale = .passfail
        #expect(try LibraryFile(url: folder.appending(path: "library.json")).load().rubric.gradeScale == .passfail)
    }

    @Test func deletingEverythingAlsoTakesBackPermission() throws {
        let model = try model(FakeServer())
        model.update { $0.mayUseAI = true }
        model.deleteEverything()
        #expect(model.library == Library())
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }
}
