import CoreModel

/// Public face of the sync engine (ADR-014 §2.3): read-only state + commands on the head of a queue.
public protocol SyncRepository: Sendable {
    /// Paused trips first, then by oldest item.
    func observeState() -> AsyncStream<SyncState>
    /// Drops a mutation; the entity is reloaded from the server (needs network).
    func discard(_ id: MutationID) async throws
    /// Puts a rejected mutation back in the queue after the user edited its draft.
    func retry(_ id: MutationID) async throws
}

public struct ObserveSyncStateUseCase: Sendable {
    private let repository: any SyncRepository
    public init(repository: any SyncRepository) { self.repository = repository }
    public func callAsFunction() -> AsyncStream<SyncState> { repository.observeState() }
}

public struct DiscardSyncItemUseCase: Sendable {
    private let repository: any SyncRepository
    public init(repository: any SyncRepository) { self.repository = repository }
    public func callAsFunction(_ id: MutationID) async throws { try await repository.discard(id) }
}

public struct RetrySyncItemUseCase: Sendable {
    private let repository: any SyncRepository
    public init(repository: any SyncRepository) { self.repository = repository }
    public func callAsFunction(_ id: MutationID) async throws { try await repository.retry(id) }
}
