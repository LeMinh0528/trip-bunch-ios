import ChatDomain
import CoreModel
import Foundation
import Presentation
import TripDomain

@MainActor
final class ChatViewModel: ObservableObject {
    @Published private(set) var state: ChatUiState
    let effects = EffectQueue<ChatUiEffect>()

    private let chat: any ChatRepository
    private let observeTripMembers: ObserveTripMembersUseCase
    private let connectivity: any Connectivity
    private let sendMessage: SendChatMessageUseCase
    private var hasLoadedNewest = false
    private var newestTask: Task<Void, Never>?

    init(
        tripId: TripID, chat: any ChatRepository, observeTripMembers: ObserveTripMembersUseCase,
        connectivity: any Connectivity, sendMessage: SendChatMessageUseCase
    ) {
        self.chat = chat
        self.observeTripMembers = observeTripMembers
        self.connectivity = connectivity
        self.sendMessage = sendMessage
        state = ChatUiState(tripId: tripId)
    }

    func observe() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.observeMessages() }
            group.addTask { await self.observeMembers() }
            group.addTask { await self.observeConnectivity() }
        }
    }

    private func observeMessages() async {
        for await messages in chat.observeMessages(state.tripId) {
            state.messages = messages
            await chat.markRead(state.tripId) // the room is on screen: clears the chat button's red dot
        }
    }

    private func observeMembers() async {
        for await value in observeTripMembers(state.tripId) {
            state.trip = value.trip
            state.members = value.members
        }
    }

    /// CHT-01 on open and every time the network comes back (fills what realtime missed).
    private func observeConnectivity() async {
        for await online in connectivity.observeIsOnline() {
            let cameBack = online && !state.isOnline
            state.isOnline = online
            if online, cameBack || newestTask == nil { loadNewest() }
            if !online, !hasLoadedNewest {
                state.isFetching = false
                state.loadError = .offline
            }
        }
    }

    func send(_ intent: ChatIntent) {
        switch intent {
        case .draftChanged(let text): state.draft = ChatRules.capped(text)
        case .send: sendDraft()
        case .close: effects.send(.close)
        case .openMembers: effects.send(.openMembers)
        case .loadOlder: loadOlder()
        case .retry: if state.isOnline { loadNewest() }
        case .openRejected: effects.send(.openSyncStatus)
        }
    }

    private func loadNewest() {
        newestTask?.cancel()
        state.isFetching = true
        state.loadError = nil
        newestTask = Task {
            do {
                let cursor = try await chat.loadPage(state.tripId, cursor: nil)
                // A later reload (network back) keeps the cursor already paged up to.
                if !hasLoadedNewest { state.olderCursor = cursor }
                hasLoadedNewest = true
            } catch is CancellationError {
                return
            } catch let error as AppError where error.code == .tripLocked {
                effects.send(.closedRemotely)
            } catch {
                state.loadError = (error as? AppError)?.code ?? .server
            }
            state.isFetching = false
        }
    }

    /// CHT-03: 50 older messages; a failure keeps the list and shows the retry line at the top.
    private func loadOlder() {
        guard let cursor = state.olderCursor, !state.isLoadingOlder else { return }
        state.isLoadingOlder = true
        state.loadOlderFailed = false
        Task {
            do {
                state.olderCursor = try await chat.loadPage(state.tripId, cursor: cursor)
            } catch let error as AppError where error.code == .tripLocked {
                effects.send(.closedRemotely)
            } catch {
                state.loadOlderFailed = true
            }
            state.isLoadingOlder = false
        }
    }

    /// CHT-04: cleared at once, put back if the local write fails.
    private func sendDraft() {
        let text = state.draft
        guard ChatRules.isSendable(text) else { return }
        state.draft = ""
        Task {
            do {
                try await sendMessage(state.tripId, text: text)
            } catch {
                if state.draft.isEmpty { state.draft = text }
                effects.send(.error(tr("err_local_write_failed")))
            }
        }
    }
}
