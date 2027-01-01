#if DEBUG
import Foundation
import GraderCore
import UIKit

/// Stands in for the server and the camera in UI tests and App Store screenshots. Reading
/// the page, the permission, the marks and the purchase are all the app's own. Every launch
/// starts like a fresh install. Not part of a Release build.
final class Demo: Sendable {
    static let shared: Demo? = ProcessInfo.processInfo.environment["GRADER_DEMO_CHECKS_USED"]
        .flatMap { Int($0) }.map { Demo(checksUsed: $0) }

    private let server: DemoServer
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    private init(checksUsed: Int) {
        server = DemoServer(used: checksUsed)
    }

    @MainActor func makeModel(_ store: Store) -> GraderModel {
        GraderModel(
            plan: Links.plan,
            file: LibraryFile(url: folder.appending(path: "library.json")),
            client: CheckClient(baseURL: Links.site, transport: server),
            proof: {
                await store.refresh()
                return AppStoreProof(appTransaction: "demo", subscription: store.subscription)
            }
        )
    }

    /// A photo of a page with these lines on it.
    @MainActor static func photo(of lines: [String]) -> Data {
        let size = CGSize(width: 1200, height: 1600)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.9) { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            for (row, line) in lines.enumerated() {
                (line as NSString).draw(
                    at: CGPoint(x: 120, y: 140 + CGFloat(row) * 110),
                    withAttributes: [.font: UIFont.systemFont(ofSize: 52), .foregroundColor: UIColor.black]
                )
            }
        }
    }
}

/// Marks an answer right when it matches the key exactly, and half right when it's the
/// start of the right answer. Counts checks like the real server.
private actor DemoServer: Transport {
    private struct Body: Decodable {
        struct Question: Decodable { let number, text, answer: String }
        let subscription: String?
        let key: [Question]
        let work: String
    }

    private var used: Int

    init(used: Int) { self.used = used }

    func send(_ request: URLRequest) async throws -> (body: Data, status: Int) {
        try await Task.sleep(for: .seconds(1))
        let body = try JSONDecoder().decode(Body.self, from: request.httpBody ?? Data())
        let isPlus = body.subscription != nil
        let limit = isPlus ? Links.plan.plusChecksPerMonth : Links.plan.freeChecksPerMonth
        let isAllowed = used < limit
        if isAllowed { used += 1 }
        let allowance: [String: Any] = [
            "plan": isPlus ? "plus" : "free", "used": used, "limit": limit,
            "resetsAt": Date.now.addingTimeInterval(20 * 86_400).ISO8601Format(),
        ]
        guard isAllowed else {
            return (try reply(["error": "", "code": "allowance_used", "allowance": allowance]), 402)
        }
        let answers = QuestionParser.parse(body.work)
        let result = body.key.map { question -> [String: Any] in
            let answer = answers.first { $0.number == question.number }?.answer ?? ""
            let isRight = answer == question.answer
            let isStart = !isRight && !answer.isEmpty && question.answer.hasPrefix(answer)
            return [
                "questionNumber": question.number, "text": question.text, "correctAnswer": question.answer,
                "studentAnswer": answer.isEmpty ? "No answer found" : answer,
                "correct": isRight, "partial": isStart, "needsReview": false,
                "explanation": isRight ? "Matches the key." : isStart ? "On the right track, but it stops short." : "The key says \(question.answer).",
            ]
        }
        return (try reply(["result": result, "allowance": allowance]), 200)
    }

    private func reply(_ object: [String: Any]) throws -> Data { try JSONSerialization.data(withJSONObject: object) }
}
#endif
