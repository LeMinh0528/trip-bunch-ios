import AppComposition
import SwiftUI

@main
struct TripBunchApp: App {
    @StateObject private var app: AppModel
    private let navigator: AppNavigator

    init() {
        let container = AppContainer()
        let model = AppModel(container: container)
        _app = StateObject(wrappedValue: model)
        navigator = AppNavigator(container: container, app: model)
        CrashReporting.start()
        BackgroundSync.register()
    }

    var body: some Scene {
        WindowGroup {
            RootView(app: app, navigator: navigator)
        }
    }
}
