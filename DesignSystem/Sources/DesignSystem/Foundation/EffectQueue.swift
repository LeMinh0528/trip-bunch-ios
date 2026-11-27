import Foundation

/// One-shot UI effects of a ViewModel (CODING_RULES §3: consume exactly once, never replayed on re-subscribe).
/// Effects sent while no view listens are buffered and delivered to the next subscriber, then dropped.
/// The View subscribes in `.task { for await effect in viewModel.effects.stream() { … } }`.
@MainActor
public final class EffectQueue<Effect: Sendable> {
    private var buffer: [Effect] = []
    private var continuation: AsyncStream<Effect>.Continuation?
    private var token = UUID()

    public init() {}

    public func send(_ effect: Effect) {
        if let continuation, case .enqueued = continuation.yield(effect) { return }
        continuation = nil
        buffer.append(effect)
    }

    public func stream() -> AsyncStream<Effect> {
        continuation?.finish()
        let current = UUID()
        token = current
        return AsyncStream { continuation in
            self.continuation = continuation
            for effect in buffer { continuation.yield(effect) }
            buffer.removeAll()
            continuation.onTermination = { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.token == current else { return }
                    self.continuation = nil
                }
            }
        }
    }
}

/// Copy of `value` with `change` applied: lets a `#Preview` show a variant of a sample state in one expression.
public func previewVariant<Value>(_ value: Value, _ change: (inout Value) -> Void) -> Value {
    var copy = value
    change(&copy)
    return copy
}
