/// Platform network reachability, implemented in the App target (NWPathMonitor).
public protocol Connectivity: Sendable {
    /// Emits the current value first, then every change.
    func observeIsOnline() -> AsyncStream<Bool>
}

/// Fixed value; for previews and tests.
public struct FixedConnectivity: Connectivity {
    public let isOnline: Bool
    public init(isOnline: Bool) { self.isOnline = isOnline }
    public func observeIsOnline() -> AsyncStream<Bool> {
        let value = isOnline
        return AsyncStream { $0.yield(value) }
    }
}
