import Foundation

extension AsyncStream where Element: Sendable {
    /// Transforms every element; the source is consumed in a task cancelled with the returned stream.
    public func mapStream<T: Sendable>(_ transform: @escaping @Sendable (Element) -> T) -> AsyncStream<T> {
        let source = self
        return AsyncStream<T>(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task {
                for await element in source { continuation.yield(transform(element)) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Drops nil results of `transform`.
    public func compactMapStream<T: Sendable>(_ transform: @escaping @Sendable (Element) -> T?) -> AsyncStream<T> {
        let source = self
        return AsyncStream<T>(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task {
                for await element in source {
                    if let value = transform(element) { continuation.yield(value) }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Drops consecutive duplicates.
    public func removeDuplicates() -> AsyncStream<Element> where Element: Equatable {
        let source = self
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task {
                var last: Element?
                for await element in source where element != last {
                    last = element
                    continuation.yield(element)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// Emits once both sources have produced a value, then on every change of either.
public func combineLatest<A: Sendable, B: Sendable>(
    _ a: AsyncStream<A>, _ b: AsyncStream<B>
) -> AsyncStream<(A, B)> {
    AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
        let latest = Latest<A, B>()
        let taskA = Task {
            for await value in a { if let pair = latest.set(a: value) { continuation.yield(pair) } }
        }
        let taskB = Task {
            for await value in b { if let pair = latest.set(b: value) { continuation.yield(pair) } }
        }
        continuation.onTermination = { _ in
            taskA.cancel()
            taskB.cancel()
        }
    }
}

public func combineLatest<A: Sendable, B: Sendable, C: Sendable>(
    _ a: AsyncStream<A>, _ b: AsyncStream<B>, _ c: AsyncStream<C>
) -> AsyncStream<(A, B, C)> {
    combineLatest(combineLatest(a, b), c).mapStream { ($0.0.0, $0.0.1, $0.1) }
}

public func combineLatest<A: Sendable, B: Sendable, C: Sendable, D: Sendable>(
    _ a: AsyncStream<A>, _ b: AsyncStream<B>, _ c: AsyncStream<C>, _ d: AsyncStream<D>
) -> AsyncStream<(A, B, C, D)> {
    combineLatest(combineLatest(a, b), combineLatest(c, d)).mapStream { ($0.0.0, $0.0.1, $0.1.0, $0.1.1) }
}

private final class Latest<A: Sendable, B: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var a: A?
    private var b: B?

    func set(a value: A) -> (A, B)? {
        lock.withLock {
            a = value
            return b.map { (value, $0) }
        }
    }

    func set(b value: B) -> (A, B)? {
        lock.withLock {
            b = value
            return a.map { ($0, value) }
        }
    }
}

/// Simulated latency for the in-memory placeholder repositories.
/// ponytail: fake delay, remove with the real API/GRDB implementations.
public func simulatedLatency(milliseconds: UInt64 = 350) async {
    try? await Task.sleep(nanoseconds: milliseconds * 1_000_000)
}
