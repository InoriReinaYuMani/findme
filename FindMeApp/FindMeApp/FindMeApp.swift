import FirebaseCore
import SwiftUI

@main
struct FindMeApp: App {
    @StateObject private var viewModel = RoomViewModel()

    init() {
        if Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil {
            FirebaseApp.configure()
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
        }
    }
}
