import GraderCore
import SwiftUI

@main
struct GraderApp: App {
    @State private var store: Store
    @State private var grader: GraderModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let store = Store(productIDs: Links.plan.subscriptionProductIds)
        _store = State(initialValue: store)
        _grader = State(initialValue: Self.makeModel(store))
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(grader)
                .environment(store)
                .task { await store.refresh() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active, grader.isLocked { grader.open() }
                }
        }
    }

    private static func makeModel(_ store: Store) -> GraderModel {
        #if DEBUG
        if let demo = Demo.shared { return demo.makeModel(store) }
        #endif
        return GraderModel(
            plan: Links.plan,
            file: LibraryFile(url: URL.applicationSupportDirectory.appending(path: "library.json")),
            client: CheckClient(baseURL: Links.site),
            proof: { try await store.proof() }
        )
    }
}

enum Links {
    /// The website's address, from Config/Site.xcconfig.
    static let site: URL = {
        let text = Bundle.main.object(forInfoDictionaryKey: "GraderSite") as? String ?? ""
        guard let url = URL(string: text), url.host() != nil else {
            fatalError("GRADER_SITE in ios/Config/Site.xcconfig is not an address: \(text)")
        }
        return url
    }()
    static let privacy = site.appending(path: "privacy")
    static let support = URL(string: "mailto:notcarolfolt@gmail.com")!
    /// Apple's standard license agreement, which covers apps without their own.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    /// The same file the server enforces.
    static let plan: AppPlan = {
        guard let url = Bundle.main.url(forResource: "app-plan", withExtension: "json"),
              let plan = try? JSONDecoder().decode(AppPlan.self, from: Data(contentsOf: url)) else {
            fatalError("shared/app-plan.json is missing from the app")
        }
        return plan
    }()
}
