import SwiftUI

@main
@MainActor
struct ChantGuruApp: App {
    @StateObject private var session = LearningSession()
    var body: some Scene {
        WindowGroup {
            RootView(session: session)
        }
    }
}
