import Foundation

/// Backend + web endpoints of the running build (alpha or prod), set per build configuration in
/// `TripBunch/Configuration/{Alpha,Prod}.xcconfig` and written into Info.plist as `TB*` keys.
/// The only place that reads them; everything else gets this value (or what it derives) by injection.
public struct AppEnvironment: Sendable {
    public enum Name: String, Sendable { case alpha, prod }

    public let name: Name
    /// REST base, e.g. `https://api.tripbunchapp.com/v1`. TODO(api): hand to the generated client.
    public let apiBaseURL: URL
    /// Invite links (`/i/{token}`) and Universal Links, e.g. `https://tripbunchapp.com`.
    public let webBaseURL: URL

    /// Crashes on a missing or malformed key in every configuration: a misconfigured build must never fall back to
    /// another environment's backend (an alpha build silently talking to prod).
    public static func fromInfoPlist(_ bundle: Bundle = .main) -> AppEnvironment {
        func string(_ key: String) -> String {
            guard let value = bundle.object(forInfoDictionaryKey: key) as? String, !value.isEmpty, !value.contains("$(") else {
                fatalError("Info.plist key \(key) is missing — check the build configuration's xcconfig")
            }
            return value
        }
        func url(_ key: String) -> URL {
            guard let url = URL(string: string(key)), url.scheme != nil, url.host() != nil else {
                fatalError("Info.plist key \(key) is not an absolute URL: \(string(key))")
            }
            return url
        }
        guard let name = Name(rawValue: string("TBEnvironment")) else {
            fatalError("Info.plist key TBEnvironment has an unknown value: \(string("TBEnvironment"))")
        }
        return AppEnvironment(name: name, apiBaseURL: url("TBApiBaseURL"), webBaseURL: url("TBWebBaseURL"))
    }
}
