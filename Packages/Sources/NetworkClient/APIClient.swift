package import CoreModel
package import Foundation
import HTTPTypes
package import OpenAPIRuntime
import OpenAPIURLSession

/// The generated `Client` (from openapi.yaml, never edited) with the app's middlewares, plus the stored session.
/// One instance for the whole app, built in AppComposition and shared by every Data module.
package final class APIClient: Sendable {
    package let client: Client
    package let session: SessionStore
    /// `…/v1`; the realtime socket is `<baseURL>/ws`.
    package let baseURL: URL
    /// Set by any `426 UPGRADE_REQUIRED` (FR-USER-17): root navigation shows SCR-030 only.
    package let upgradeRequired: Broadcast<Bool>

    /// - Parameter baseURL: `AppEnvironment.apiBaseURL` (`…/v1`; Local.xcconfig can point debug builds at a local backend).
    package init(baseURL: URL, appVersion: String) {
        let upgrade = Broadcast(false)
        let common = AppMiddleware(appVersion: appVersion) { upgrade.send(true) }
        let transport = URLSessionTransport()
        let configuration = Configuration(dateTranscoder: GoDateTranscoder())
        // Refresh uses a client without AuthMiddleware: no bearer, and a 401 there cannot loop into another refresh.
        let bare = Client(serverURL: baseURL, configuration: configuration, transport: transport, middlewares: [common])
        let session = SessionStore(
            refresh: { refreshToken in
                try await bare.authRefresh(body: .json(.init(refreshToken: refreshToken))).ok.body.json
            },
            guestAgain: { user in
                try await bare.authGuest(body: .json(.init(
                    deviceId: SessionStore.deviceID(), displayName: user.displayName, locale: .init(rawValue: user.locale.rawValue)
                ))).ok.body.json
            }
        )
        upgradeRequired = upgrade
        self.session = session
        self.baseURL = baseURL
        client = Client(
            serverURL: baseURL, configuration: configuration, transport: transport,
            middlewares: [common, AuthMiddleware(session: session), ExplicitNullsMiddleware()]
        )
    }

    /// Runs generated calls; every failure comes out as `AppError` (`CancellationError` stays itself).
    package func call<T: Sendable>(_ body: (Client) async throws -> T) async throws -> T {
        do {
            return try await body(client)
        } catch {
            throw Self.appError(error)
        }
    }

    static func appError(_ error: any Error) -> any Error {
        let cause = (error as? ClientError)?.underlyingError ?? error
        switch cause {
        case is CancellationError: return cause
        case let failure as HTTPFailure: return failure.error
        case let appError as AppError: return appError
        case is URLError: return AppError(.network)
        default: return AppError(.server) // e.g. an undocumented 2xx the generated `.ok` accessor refuses
        }
    }
}

/// Tokens + last known user in the Keychain (MOBILE §4), and the one in-flight refresh (MOBILE §2): the refresh token
/// rotates on every use, so two parallel refreshes would send a stale one and the server would revoke the whole session.
package actor SessionStore {
    package typealias Stored = Components.Schemas.AuthSession

    private static let key = "session"
    private static let expiredKey = "session_expired"
    /// What the Keychain held at launch: lets the app show its session before any request (ONB-01, offline too).
    package nonisolated let initial: Stored?
    private var stored: Stored?
    private var refreshing: Task<String?, any Error>?
    private let refresh: @Sendable (String) async throws -> Stored
    private let guestAgain: @Sendable (Components.Schemas.User) async throws -> Stored
    /// The server rejected the refresh token of a Google account (error-states §4.1): the session, local data and
    /// outbox are kept, but `current` is nil until the user signs in again, so sync, realtime and refresh pause.
    package nonisolated let expired: Broadcast<Bool>
    /// The 90-day cleanup deleted this device's guest (FR-USER-15) and a new guest was started; cleared by the app.
    package nonisolated let guestReset = Broadcast(false)
    /// Yields the session that replaced the stored one during a refresh (a new guest), or nil when it is gone.
    package nonisolated let replaced: AsyncStream<Stored?>
    private let replacedContinuation: AsyncStream<Stored?>.Continuation

    init(
        refresh: @escaping @Sendable (String) async throws -> Stored,
        guestAgain: @escaping @Sendable (Components.Schemas.User) async throws -> Stored
    ) {
        self.refresh = refresh
        self.guestAgain = guestAgain
        initial = Keychain.read(Self.key).flatMap { try? JSONDecoder().decode(Stored.self, from: $0) }
        stored = initial
        expired = Broadcast(initial != nil && Keychain.read(Self.expiredKey) != nil)
        (replaced, replacedContinuation) = AsyncStream.makeStream()
    }

    /// nil while signed out or expired: every caller (AuthMiddleware, SyncEngine, RealtimeClient) then stands still.
    package var current: Stored? { expired.current ? nil : stored }

    /// nil = signed out (tokens deleted from the Keychain). Any save ends the expired state.
    package func save(_ session: Stored?) {
        stored = session
        Keychain.write(Self.key, session.flatMap { try? JSONEncoder().encode($0) })
        if expired.current {
            Keychain.write(Self.expiredKey, nil)
            expired.send(false)
        }
    }

    package func saveUser(_ user: Components.Schemas.User) {
        guard var session = stored else { return }
        session.user = user
        save(session)
    }

    /// Stable per install, kept on sign-out; on iOS the Keychain also survives reinstalling (MOBILE §5.1).
    package nonisolated static func deviceID() -> String {
        if let data = Keychain.read("device_id"), let id = String(data: data, encoding: .utf8) { return id }
        let id = UUID().uuidString.lowercased()
        Keychain.write("device_id", Data(id.utf8))
        return id
    }

    /// Access token to retry with after `rejected` got a 401; nil = the session is gone.
    package func freshAccessToken(after rejected: String) async throws -> String? {
        guard !expired.current else { return nil }
        if let stored, stored.accessToken != rejected { return stored.accessToken } // another request already refreshed
        if let refreshing { return try await refreshing.value }
        guard let refreshToken = stored?.refreshToken else { return nil }
        let task = Task { try await rotate(refreshToken) }
        refreshing = task
        defer { refreshing = nil }
        return try await task.value
    }

    private func rotate(_ refreshToken: String) async throws -> String? {
        do {
            let next = try await refresh(refreshToken)
            save(next)
            return next.accessToken
        } catch {
            guard Self.status(error) == 401 else {
                throw APIClient.appError(error) // network / server: keep the session, try again later
            }
            guard let old = stored else { return nil }
            if old.user.isGuest { return try await reenterGuest(old) }
            Keychain.write(Self.expiredKey, Data("1".utf8))
            expired.send(true)
            return nil
        }
    }

    /// POST /auth/guest with this device_id: the same guest comes back while it exists (refresh token unused 30+ days),
    /// nothing shown. Another user = the old guest was deleted (FR-USER-15): keep the new one, raise `guestReset`; the
    /// failed request is not retried. A 4xx (name no longer accepted) signs out → SCR-001.
    private func reenterGuest(_ old: Stored) async throws -> String? {
        do {
            let next = try await guestAgain(old.user)
            save(next)
            if next.user.id == old.user.id { return next.accessToken }
            guestReset.send(true)
            replacedContinuation.yield(next)
            return nil
        } catch {
            guard let status = Self.status(error), (400..<500).contains(status) else { throw APIClient.appError(error) }
            save(nil)
            replacedContinuation.yield(nil)
            return nil
        }
    }

    private static func status(_ error: any Error) -> Int? {
        ((error as? ClientError)?.underlyingError as? HTTPFailure)?.status
    }
}

/// JSON keys the current task's request body must carry as `null`. The generated encoder omits nil optionals, but a
/// PATCH clears a field only with an explicit `null` (`TripUpdate`: "Gửi `null` để xoá trường tuỳ chọn"):
/// `try await ExplicitNulls.$keys.withValue(["start_date"]) { try await api.call { … } }`.
package enum ExplicitNulls {
    @TaskLocal package static var keys: Set<String> = []
}

/// Adds the `ExplicitNulls.keys` missing from a JSON object body as `null`; every other request passes untouched.
struct ExplicitNullsMiddleware: ClientMiddleware {
    func intercept(
        _ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String,
        next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)
    ) async throws -> (HTTPResponse, HTTPBody?) {
        let keys = ExplicitNulls.keys
        guard !keys.isEmpty, let body,
              let data = try Self.addingNulls(keys, to: try await Data(collecting: body, upTo: 1 << 20))
        else { return try await next(request, body, baseURL) }
        var request = request
        request.headerFields[.contentLength] = String(data.count)
        return try await next(request, HTTPBody(data), baseURL)
    }

    /// The JSON object with each missing key set to `null`; nil when the body is not a JSON object.
    static func addingNulls(_ keys: Set<String>, to json: Data) throws -> Data? {
        guard var object = try JSONSerialization.jsonObject(with: json) as? [String: Any] else { return nil }
        for key in keys where object[key] == nil { object[key] = NSNull() }
        return try JSONSerialization.data(withJSONObject: object)
    }
}

/// Bearer token on every operation that needs one; on 401, one shared refresh, then the request is sent once more.
private struct AuthMiddleware: ClientMiddleware {
    /// `security: []` in openapi.yaml.
    static let publicOperations: Set<String> = ["authGuest", "authOAuth", "authRefresh"]
    let session: SessionStore

    func intercept(
        _ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String,
        next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)
    ) async throws -> (HTTPResponse, HTTPBody?) {
        guard !Self.publicOperations.contains(operationID), let token = await session.current?.accessToken else {
            return try await next(request, body, baseURL)
        }
        var request = request
        request.headerFields[.authorization] = "Bearer \(token)"
        let (response, responseBody) = try await next(request, body, baseURL)
        guard response.status == .unauthorized, let fresh = try await session.freshAccessToken(after: token) else {
            return (response, responseBody)
        }
        request.headerFields[.authorization] = "Bearer \(fresh)"
        return try await next(request, body, baseURL) // JSON bodies are Data-backed, so they can be sent again
    }
}

/// `X-App-Platform` / `X-App-Version` on every request (openapi.yaml), 426 → force-update gate, and every error status
/// turned into `AppError` from the envelope `{error: {code, message, details}}` (BACKEND_CONTRACTS §1).
private struct AppMiddleware: ClientMiddleware {
    let appVersion: String
    let onUpgradeRequired: @Sendable () -> Void

    func intercept(
        _ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String,
        next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)
    ) async throws -> (HTTPResponse, HTTPBody?) {
        var request = request
        request.headerFields[HTTPField.Name("X-App-Platform")!] = "ios"
        request.headerFields[HTTPField.Name("X-App-Version")!] = appVersion
        let (response, responseBody) = try await next(request, body, baseURL)
        let status = response.status.code
        guard status >= 400 else { return (response, responseBody) }
        if status == 426 { onUpgradeRequired() }
        var data = Data()
        if let responseBody { data = (try? await Data(collecting: responseBody, upTo: 1 << 20)) ?? Data() }
        throw HTTPFailure(status: status, error: Self.decode(data))
    }

    /// details keeps the flat values as strings (e.g. `display_name` / `email` of IDENTITY_IN_USE, `balance_minor` of
    /// MEMBER_HAS_BALANCE); nested objects (`current` of VERSION_CONFLICT, `fields`) are dropped.
    static func decode(_ data: Data) -> AppError {
        let envelope = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let error = envelope?["error"] as? [String: Any]
        let details = (error?["details"] as? [String: Any])?.compactMapValues {
            $0 as? String ?? ($0 as? NSNumber)?.stringValue
        } ?? [:]
        return AppError(code(error?["code"] as? String), details: details)
    }

    static func code(_ server: String?) -> AppError.Code {
        switch server {
        case "UNAUTHENTICATED", "FORBIDDEN_ROLE": .forbidden
        case "NOT_FOUND": .notFound
        case "VALIDATION_FAILED", "SPLIT_SUM_MISMATCH": .validation
        case "VERSION_CONFLICT": .versionConflict
        case "TRIP_LOCKED": .tripLocked
        case "INVALID_TRANSITION": .invalidTransition
        case "JOIN_LINK_INVALID", "CURSOR_EXPIRED": .gone
        case "MEMBER_HAS_BALANCE": .memberHasBalance
        case "PLACEHOLDER_TAKEN": .placeholderTaken
        case "IDENTITY_IN_USE": .identityInUse
        case "RATE_LIMITED": .rateLimited
        default: .server
        }
    }
}

/// An error status with the decoded `AppError`; the status lets the refresh tell "rejected" (401) from "failed".
struct HTTPFailure: Error {
    let status: Int
    let error: AppError
}

/// RFC 3339 as Go writes it: fractional seconds only when non-zero (`2026-11-29T04:53:54.433212Z` or `…:54Z`).
/// The runtime's default transcoder rejects the fractional form.
private struct GoDateTranscoder: DateTranscoder {
    func encode(_ date: Date) throws -> String {
        date.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
    }

    func decode(_ string: String) throws -> Date {
        if let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string) { return date }
        return try Date.ISO8601FormatStyle().parse(string)
    }
}
