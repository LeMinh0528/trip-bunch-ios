import Foundation

/// Current value + fan-out to any number of `AsyncStream` observers (each stream starts with the current value).
/// Backs the in-memory repositories; GRDB `ValueObservation` replaces it later.
public final class Broadcast<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value
    private var continuations: [UUID: AsyncStream<Value>.Continuation] = [:]

    public init(_ initial: Value) { value = initial }

    public var current: Value { lock.withLock { value } }

    public func send(_ newValue: Value) {
        let observers = lock.withLock {
            value = newValue
            return Array(continuations.values)
        }
        observers.forEach { $0.yield(newValue) }
    }

    /// Mutates the value atomically and notifies observers with the result.
    @discardableResult
    public func update<R>(_ body: (inout Value) throws -> R) rethrows -> R {
        let (result, snapshot, observers) = try lock.withLock { () throws -> (R, Value, [AsyncStream<Value>.Continuation]) in
            let result = try body(&value)
            return (result, value, Array(continuations.values))
        }
        observers.forEach { $0.yield(snapshot) }
        return result
    }

    public func stream() -> AsyncStream<Value> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let id = UUID()
            let snapshot = lock.withLock {
                continuations[id] = continuation
                return value
            }
            continuation.yield(snapshot)
            continuation.onTermination = { [weak self] _ in
                guard let self else { return }
                self.lock.withLock { self.continuations[id] = nil }
            }
        }
    }
}
