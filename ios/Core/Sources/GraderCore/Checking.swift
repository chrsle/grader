import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// How many checks are left this month. The server counts; this is its last answer.
public struct Allowance: Codable, Equatable, Sendable {
    public let plan: String
    public let used: Int
    public let limit: Int
    public let resetsAt: Date

    public init(plan: String, used: Int, limit: Int, resetsAt: Date) {
        self.plan = plan
        self.used = used
        self.limit = limit
        self.resetsAt = resetsAt
    }

    public var left: Int { max(0, limit - used) }
}

/// Apple's signed proof of this download and, if there is one, of the subscription.
public struct AppStoreProof: Equatable, Sendable {
    public let appTransaction: String
    public let subscription: String?

    public init(appTransaction: String, subscription: String?) {
        self.appTransaction = appTransaction
        self.subscription = subscription
    }
}

public enum CheckError: Error, Equatable, Sendable {
    case notAllowed
    case offline
    case allowanceUsed(Allowance)
    case appNotVerified
    case appStoreSilent
    /// The server's own words, written for the person.
    case refused(String)
    case unreadable

    public var message: String {
        switch self {
        case .notAllowed: "Nothing was sent, because Grader isn't allowed to use OpenAI. You can allow it in Settings."
        case .offline: "Couldn't reach Grader. Check your connection and try again."
        case .allowanceUsed: "You've used all your checks for this month."
        case .appNotVerified: "The App Store couldn't confirm this copy of Grader. Confirm with your Apple Account and try again."
        case .appStoreSilent: "The App Store didn't answer, so nothing was sent. Check your connection and try again."
        case .refused(let message): message
        case .unreadable: "Grader got an answer it couldn't read. Update the app or try again later."
        }
    }
}

public struct CheckedPaper: Equatable, Sendable {
    public let answers: [CheckedAnswer]
    public let allowance: Allowance
}

public protocol Transport: Sendable {
    func send(_ request: URLRequest) async throws -> (body: Data, status: Int)
}

public struct WebTransport: Transport {
    public init() {}

    public func send(_ request: URLRequest) async throws -> (body: Data, status: Int) {
        // Nothing about a student's work is kept in a cache or cookie.
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}

/// The app's one call to the server: POST /api/app/check.
public struct CheckClient: Sendable {
    private let baseURL: URL
    private let transport: Transport

    public init(baseURL: URL, transport: Transport = WebTransport()) {
        self.baseURL = baseURL
        self.transport = transport
    }

    public func check(_ work: String, against questions: [KeyQuestion], proof: AppStoreProof) async throws(CheckError) -> CheckedPaper {
        let (body, status): (Data, Int)
        do {
            var request = URLRequest(url: baseURL.appending(path: "api/app/check"))
            request.httpMethod = "POST"
            request.timeoutInterval = 70
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(Body(
                appTransaction: proof.appTransaction,
                subscription: proof.subscription,
                key: questions.map { .init(number: $0.number.trimmed, text: $0.text.trimmed, answer: $0.answer.trimmed, points: $0.points) },
                work: work
            ))
            (body, status) = try await transport.send(request)
        } catch {
            throw .offline
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard status == 200 else {
            guard let refusal = try? decoder.decode(Refusal.self, from: body) else {
                throw status >= 500 ? .refused("Grader is having trouble right now. Please try again later.") : .unreadable
            }
            switch (refusal.code, refusal.allowance) {
            case ("allowance_used", let allowance?): throw .allowanceUsed(allowance)
            case ("app_not_verified", _): throw .appNotVerified
            default: throw .refused(refusal.error)
            }
        }
        guard let reply = try? decoder.decode(Reply.self, from: body), reply.result.count == questions.count else { throw .unreadable }
        return CheckedPaper(answers: reply.result.map(\.answer), allowance: reply.allowance)
    }

    private struct Body: Encodable {
        struct Question: Encodable { let number, text, answer: String; let points: Int }
        let appTransaction: String
        let subscription: String?
        let key: [Question]
        let work: String
    }

    private struct Refusal: Decodable {
        let error: String
        let code: String?
        let allowance: Allowance?
    }

    private struct Reply: Decodable {
        let result: [Result]
        let allowance: Allowance

        struct Result: Decodable {
            let questionNumber, text, studentAnswer, correctAnswer, explanation: String
            let correct, partial, needsReview: Bool
            let points: Int?

            var answer: CheckedAnswer {
                CheckedAnswer(
                    questionNumber: questionNumber, text: text, studentAnswer: studentAnswer, correctAnswer: correctAnswer,
                    explanation: explanation, points: points ?? 1,
                    mark: correct ? .correct : partial ? .partial : .incorrect, needsReview: needsReview
                )
            }
        }
    }
}

/// What tapping Check should do next. Permission always comes before money, and both come
/// before anything leaves the phone.
public enum NextStep: Equatable, Sendable {
    case askPermission, offerPlus, check

    public static func decide(mayUseAI: Bool, isSubscribed: Bool, allowance: Allowance?, now: Date) -> NextStep {
        guard mayUseAI else { return .askPermission }
        // Only a hint to save a wasted trip. The server makes the real decision.
        if !isSubscribed, let allowance, allowance.plan == "free", allowance.left == 0, allowance.resetsAt > now { return .offerPlus }
        return .check
    }
}
