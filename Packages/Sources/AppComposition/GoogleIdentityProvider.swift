import CoreModel
import Foundation
@preconcurrency import GoogleSignIn
import UIKit
import UserDomain

/// Google sign-in with the GoogleSignIn SDK: shows Google's sheet and returns the `id_token` the backend verifies.
///
/// The client is the environment's **iOS** OAuth client (`GIDClientID` in Info.plist, set per environment in
/// Alpha.xcconfig / Prod.xcconfig): Google writes it into the token's `aud`, which the backend checks against
/// GOOGLE_CLIENT_IDS. The reversed client id is the URL scheme Google returns through (`handleGoogleSignInURL`).
/// User closing the sheet → `CancellationError` (no error shown); any other failure → `AppError(.validation)`,
/// which SCR-002 shows as `auth_err_google` (docs/operations/SETUP_LOCAL_ALPHA.md C8).
struct GoogleIdentityProvider: IdentityProvider {
    @MainActor func googleIdToken() async throws -> String {
        guard let clientID = Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String,
              !clientID.isEmpty, !clientID.contains("$(") else {
            throw AppError(.validation) // GOOGLE_IOS_CLIENT_ID is empty in this environment's xcconfig (prod: TODO(setup))
        }
        guard let presenter = UIApplication.shared.topViewController else { throw AppError(.validation) }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)

        return try await withCheckedThrowingContinuation { continuation in
            GIDSignIn.sharedInstance.signIn(withPresenting: presenter) { result, error in
                if let error {
                    if (error as NSError).domain == kGIDSignInErrorDomain,
                       (error as NSError).code == GIDSignInError.canceled.rawValue {
                        continuation.resume(throwing: CancellationError())
                    } else {
                        continuation.resume(throwing: AppError(.validation))
                    }
                } else if let token = result?.user.idToken?.tokenString {
                    continuation.resume(returning: token)
                } else {
                    continuation.resume(throwing: AppError(.validation))
                }
            }
        }
    }
}

/// Lets GoogleSignIn finish when Google opens the app back through its URL scheme. Call first in `onOpenURL`;
/// false = not a Google URL (invite links etc. go on to the app's own handler).
@MainActor public func handleGoogleSignInURL(_ url: URL) -> Bool {
    GIDSignIn.sharedInstance.handle(url)
}

private extension UIApplication {
    /// The view controller on top of the key window: Google's sheet must be presented from it.
    var topViewController: UIViewController? {
        let window = connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
