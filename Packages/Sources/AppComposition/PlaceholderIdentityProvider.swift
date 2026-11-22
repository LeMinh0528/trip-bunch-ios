import CoreModel
import UserDomain

/// Google sign-in. TODO(setup): add the GoogleSignIn SPM package, configure the client id / URL scheme, and
/// return `GIDSignIn.sharedInstance.signIn(withPresenting:)` → `idToken`; map the user cancelling to CancellationError.
struct PlaceholderIdentityProvider: IdentityProvider {
    @MainActor func googleIdToken() async throws -> String {
        await simulatedLatency(milliseconds: 600)
        return "placeholder-google-id-token"
    }
}
