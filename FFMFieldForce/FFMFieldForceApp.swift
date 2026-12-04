import SwiftUI

@main
struct FFMFieldForceApp: App {
    @StateObject private var session = AuthSession.shared

    var body: some Scene {
        WindowGroup {
            if session.isLoggedIn, let userId = session.userId {
                TrackingView(userId: userId)
            } else {
                LoginView()
            }
        }
    }
}
