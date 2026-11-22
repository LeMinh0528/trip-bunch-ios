/// Background sync trigger (MOBILE §2.1 "Kích hoạt": BGTaskScheduler).
/// TODO(setup): register `com.capybanana.tripbunch.sync` in Info.plist `BGTaskSchedulerPermittedIdentifiers`, call
/// `BGTaskScheduler.shared.register(forTaskWithIdentifier:using:launchHandler:)` at launch and submit a
/// `BGProcessingTaskRequest` (requiresNetworkConnectivity) when the outbox is not empty. Needs the real Sync engine.
enum BackgroundSync {
    static func register() {}
}

/// Crash reporting (MOBILE §4). TODO(setup): add Firebase Crashlytics (SPM), GoogleService-Info.plist and
/// `FirebaseApp.configure()`; record permanent sync failures as non-fatal (CODING_RULES §9).
enum CrashReporting {
    static func start() {}
}
