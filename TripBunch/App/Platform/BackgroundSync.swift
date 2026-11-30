import AppComposition
import BackgroundTasks
import UIKit

/// Background sync (MOBILE §2.1 "Kích hoạt": BGTaskScheduler). A processing task that needs network is asked for every
/// time the app goes to the background; when iOS runs it, the outbox is sent and every trip pulled.
@MainActor
enum BackgroundSync {
    private static let identifier = "com.capybanana.tripbunch.sync" // Info.plist BGTaskSchedulerPermittedIdentifiers

    static func register(_ container: AppContainer) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: .main) { task in
            MainActor.assumeIsolated {
                let work = Task {
                    await container.syncNow()
                    task.setTaskCompleted(success: true)
                }
                task.expirationHandler = { work.cancel() }
                schedule()
            }
        }
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { schedule() }
        }
    }

    private static func schedule() {
        let request = BGProcessingTaskRequest(identifier: identifier)
        request.requiresNetworkConnectivity = true
        try? BGTaskScheduler.shared.submit(request) // fails on the simulator; nothing to do then
    }
}

/// Crash reporting (MOBILE §4). TODO(setup): add Firebase Crashlytics (SPM), GoogleService-Info.plist and
/// `FirebaseApp.configure()`; record permanent sync failures as non-fatal (CODING_RULES §9).
enum CrashReporting {
    static func start() {}
}
