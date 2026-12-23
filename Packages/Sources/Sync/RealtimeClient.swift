import Database
import Foundation
package import GRDB
package import NetworkClient

/// `WSS /v1/ws` (FR-SYNC-07, BACKEND_CONTRACTS §9.6): connected while the app is in the foreground and signed in,
/// subscribed to every local trip. Each message only says "trip X changed": it triggers that trip's delta pull, so the
/// one place that writes server data stays `SyncEngine` + the handlers. `join_request.changed` (Owner only) goes to
/// `SyncEngine.joinRequestChanged` instead: join requests are not in the delta pull. After every (re)connect all trips are pulled,
/// which covers whatever was missed while disconnected.
package actor RealtimeClient {
    private let api: APIClient
    private let database: AppDatabase
    private let engine: SyncEngine
    private var signedIn = false
    private var foreground = true
    private var task: Task<Void, Never>?

    package init(api: APIClient, database: AppDatabase, engine: SyncEngine) {
        self.api = api
        self.database = database
        self.engine = engine
    }

    package func setSignedIn(_ value: Bool) {
        signedIn = value
        update()
    }

    package func setForeground(_ value: Bool) {
        foreground = value
        update()
    }

    private func update() {
        if signedIn, foreground {
            if task == nil { task = Task { await self.run() } }
        } else {
            task?.cancel()
            task = nil
        }
    }

    /// Reconnects forever with backoff (1s … 60s), reset after a connection that lasted a minute.
    private func run() async {
        var failures = 0
        while !Task.isCancelled {
            let started = Date()
            await connectOnce()
            failures = Date().timeIntervalSince(started) > 60 ? 1 : failures + 1
            let wait = min(60, SyncEngine.backoff(attempts: failures))
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
        }
    }

    private func connectOnce() async {
        guard let token = await api.session.current?.accessToken, let url = Self.socketURL(api.baseURL) else { return }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let socket = URLSession.shared.webSocketTask(with: request)
        socket.resume()
        let database = database
        let engine = engine
        await withTaskCancellationHandler {
            await withTaskGroup(of: Void.self) { group in
                group.addTask {
                    // Subscribe to the trips as they appear / go; the first batch also pulls everything once.
                    var subscribed: Set<String> = []
                    let tripIds = database.observe { db in Set(try String.fetchAll(db, sql: "SELECT id FROM trips")) }
                    for await ids in tripIds {
                        for id in ids.subtracting(subscribed) { try? await socket.send(.string(Self.message("subscribe", id))) }
                        for id in subscribed.subtracting(ids) { try? await socket.send(.string(Self.message("unsubscribe", id))) }
                        if subscribed.isEmpty { Task { await engine.syncAll() } }
                        subscribed = ids
                    }
                }
                group.addTask {
                    while !Task.isCancelled {
                        guard let message = try? await socket.receive() else { return }
                        guard let (type, tripId, id) = Self.parse(message) else { continue }
                        if type == "join_request.changed" {
                            engine.joinRequestChanged.send((tripId, id))
                        } else {
                            Task { await engine.pull(tripId) }
                        }
                    }
                }
                await group.next() // the receive loop ends when the socket closes or fails
                group.cancelAll()
            }
        } onCancel: {
            socket.cancel(with: .goingAway, reason: nil)
        }
        socket.cancel(with: .goingAway, reason: nil)
        // Handshake refused with 401: the access token expired; refresh it before the next attempt.
        if (socket.response as? HTTPURLResponse)?.statusCode == 401 {
            _ = try? await api.session.freshAccessToken(after: token)
        }
    }

    /// `https://host/v1` → `wss://host/v1/ws`.
    static func socketURL(_ base: URL) -> URL? {
        guard var parts = URLComponents(url: base.appendingPathComponent("ws"), resolvingAgainstBaseURL: false) else { return nil }
        parts.scheme = parts.scheme == "https" ? "wss" : "ws"
        return parts.url
    }

    static func message(_ type: String, _ tripId: String) -> String {
        #"{"type":"\#(type)","trip_id":"\#(tripId)"}"#
    }

    /// `type`, `trip_id` and `id` of a server message `{type, trip_id, seq, entity, op, id, version, data}`.
    static func parse(_ message: URLSessionWebSocketTask.Message) -> (type: String, tripId: String, id: String)? {
        let data: Data
        switch message {
        case .string(let text): data = Data(text.utf8)
        case .data(let bytes): data = bytes
        @unknown default: return nil
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tripId = json["trip_id"] as? String else { return nil }
        return (json["type"] as? String ?? "", tripId, json["id"] as? String ?? "")
    }
}
