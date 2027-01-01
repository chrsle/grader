import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import GraderCore

final class FakeServer: Transport, @unchecked Sendable {
    var reply: (String, Int)?
    private(set) var requests: [URLRequest] = []

    init(_ body: String? = nil, status: Int = 200) { reply = body.map { ($0, status) } }

    func send(_ request: URLRequest) async throws -> (body: Data, status: Int) {
        requests.append(request)
        guard let reply else { throw URLError(.notConnectedToInternet) }
        return (Data(reply.0.utf8), reply.1)
    }
}

/// shared/check-case.json, which the real route in src/app/api/app/check is tested against too.
enum Contract {
    static func json(_ part: String) -> String {
        let root = URL(fileURLWithPath: #filePath).pathComponents.dropLast(5).joined(separator: "/")
        let file = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: "\(root)/shared/check-case.json"))) as! [String: Any]
        return String(decoding: try! JSONSerialization.data(withJSONObject: file[part]!, options: .sortedKeys), as: UTF8.self)
    }
}

let goodReply = Contract.json("reply")
private let questions = [KeyQuestion(number: " 1 ", text: "2 + 2", answer: "4", points: 3), KeyQuestion(number: "2", answer: "15")]
private let proof = AppStoreProof(appTransaction: "app.jws", subscription: nil)

private func check(_ server: FakeServer, proof: AppStoreProof = proof) async -> Result<CheckedPaper, CheckError> {
    let client = CheckClient(baseURL: URL(string: "https://grader.test")!, transport: server)
    do { return .success(try await client.check("1. 4", against: questions, proof: proof)) } catch { return .failure(error) }
}

@Test func sendsOnlyTheKeyTheWorkAndApplesProof() async throws {
    let server = FakeServer(goodReply)
    _ = await check(server, proof: AppStoreProof(appTransaction: "app.jws", subscription: "sub.jws"))
    let request = try #require(server.requests.first)
    #expect(request.url?.absoluteString == "https://grader.test/api/app/check")
    #expect(request.httpMethod == "POST")
    var body = try #require(JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any])
    #expect(body.removeValue(forKey: "appTransaction") as? String == "app.jws")
    #expect(body.removeValue(forKey: "subscription") as? String == "sub.jws")
    let rest = String(decoding: try JSONSerialization.data(withJSONObject: body, options: .sortedKeys), as: UTF8.self)
    #expect(rest == Contract.json("request"), "nothing else is sent")
}

@Test func readsTheMarksAndTheAllowance() async throws {
    let paper = try await check(FakeServer(goodReply)).get()
    #expect(paper.answers.map(\.mark) == [.correct, .incorrect])
    #expect(paper.answers.map(\.needsReview) == [false, true])
    #expect(paper.answers.map(\.points) == [3, 1])
    #expect(paper.allowance.left == 19)
    #expect(paper.allowance.resetsAt == Date(timeIntervalSince1970: 1_801_440_000))
}

@Test func explainsEveryRefusal() async {
    #expect(await check(FakeServer(Contract.json("refusal"), status: 402)) == .failure(.allowanceUsed(
        Allowance(plan: "free", used: 20, limit: 20, resetsAt: Date(timeIntervalSince1970: 1_801_440_000)))))
    #expect(await check(FakeServer(#"{"error":"x","code":"app_not_verified"}"#, status: 401)) == .failure(.appNotVerified))
    #expect(await check(FakeServer(#"{"error":"Busy today.","code":"busy"}"#, status: 503)) == .failure(.refused("Busy today.")))
    #expect(await check(FakeServer("<html>", status: 502)) == .failure(.refused("Grader is having trouble right now. Please try again later.")))
    #expect(await check(FakeServer("<html>", status: 404)) == .failure(.unreadable))
    #expect(await check(FakeServer("{}")) == .failure(.unreadable))
    #expect(await check(FakeServer(#"{"result":[],"allowance":{"plan":"free","used":1,"limit":20,"resetsAt":"2027-02-01T00:00:00Z"}}"#)) == .failure(.unreadable))
    #expect(await check(FakeServer()) == .failure(.offline))
}

@Test func asksPermissionBeforeAnythingElse() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let empty = Allowance(plan: "free", used: 20, limit: 20, resetsAt: now + 60)
    func next(_ mayUseAI: Bool, _ subscribed: Bool, _ allowance: Allowance?, _ date: Date) -> NextStep {
        .decide(mayUseAI: mayUseAI, isSubscribed: subscribed, allowance: allowance, now: date)
    }
    #expect(next(false, true, nil, now) == .askPermission)
    #expect(next(false, false, empty, now) == .askPermission)
    #expect(next(true, false, nil, now) == .check)
    #expect(next(true, false, empty, now) == .offerPlus)
    #expect(next(true, true, empty, now) == .check, "someone who just subscribed isn't stopped by an old count")
    #expect(next(true, false, empty, now + 61) == .check, "a new month")
}
