import CoreModel
import CoreModelUI
import DesignSystem
import Foundation
import TripDomain

@MainActor
final class MembersViewModel: ObservableObject {
    @Published private(set) var state = MembersUiState()
    let effects = EffectQueue<MembersUiEffect>()
    private let tripId: TripID
    private let deps: MembersDependencies

    init(tripId: TripID, dependencies: MembersDependencies) {
        self.tripId = tripId
        deps = dependencies
    }

    /// Runs for the lifetime of the view (`.task`).
    func observe() async {
        let source = combineLatest(
            deps.trips.observeTrip(tripId), deps.members.observeMembers(tripId),
            deps.members.observeJoinRequests(tripId), deps.connectivity.observeIsOnline()
        )
        var refreshed = false
        for await (trip, members, requests, isOnline) in source {
            state.isLoading = false
            state.loadError = trip == nil ? .notFound : nil
            state.trip = trip
            state.members = members.filter(\.isActive).sorted { ($0.role == .owner ? 0 : 1) < ($1.role == .owner ? 0 : 1) }
            state.requests = requests.sorted { $0.createdAt > $1.createdAt }
            state.isOnline = isOnline
            // Last request handled (here or elsewhere): the "Chờ duyệt" sheet closes itself.
            if requests.isEmpty, state.sheet == .pending {
                state.sheet = nil
                effects.send(.snackbar(tr("mem_pending_all_done"), isError: false, retry: nil))
            }
            guard let trip, isOnline, !refreshed else { continue }
            refreshed = true
            Task { await refreshOnline(trip) }
        }
    }

    func send(_ intent: MembersIntent) {
        switch intent {
        case .retryLoad, .retryRequests:
            if let trip = state.trip { Task { await refreshOnline(trip) } }
        case .showQr:
            state.sheet = nil
            guard let trip = state.trip, let url = trip.joinURL else { return }
            effects.send(.showQr(InviteQrPayload(
                url: url, tripTitle: trip.title, icon: trip.icon, color: trip.color,
                dates: DateText.range(trip.startDate, trip.endDate)
            )))
        case .openInvite: state.sheet = .invite
        case .openPending: state.sheet = .pending
        case .linkCopied:
            effects.send(.snackbar(tr("inv_copied"), isError: false, retry: nil))
        case .approve(let id): approve(id)
        case .reject(let id): reject(id)
        case .openAddPlaceholder: openSheet(.addPlaceholder, name: "")
        case .openNickname(let member): openSheet(.nickname(member), name: member.displayName)
        case .openRename(let member): openSheet(.rename(member), name: member.displayName)
        case .openMerge(let member): openSheet(.merge(member), name: "")
        case .nameChanged(let text):
            state.nameInput = text
            state.nameError = nil
        case .submitName: submitName()
        case .dismissSheet: state.sheet = nil
        case .remove(let member): state.dialog = .confirmRemove(member)
        case .unassign(let member):
            state.dialog = state.trip?.status == .settled ? .unassignSettled(member) : .confirmUnassign(member)
        case .mergeInto(let member):
            guard case .merge(let placeholder) = state.sheet else { return }
            state.sheet = nil
            state.dialog = .confirmMerge(placeholder: placeholder, into: member)
        case .confirmDialog: confirmDialog()
        case .dismissDialog: state.dialog = nil
        case .viewBalance(let member):
            state.dialog = nil
            effects.send(.openBalance(tripId, member))
        }
    }

    // MARK: Writes

    private func refreshOnline(_ trip: Trip) async {
        if trip.joinURL == nil { _ = try? await deps.getJoinLink(trip.id) }
        guard trip.isOwner else { return }
        do {
            try await deps.members.refreshJoinRequests(trip.id)
            state.requestsFailed = false
        } catch {
            state.requestsFailed = true
        }
    }

    private func openSheet(_ sheet: MembersSheet, name: String) {
        state.nameInput = name
        state.nameError = nil
        state.sheet = sheet
    }

    private func submitName() {
        guard let sheet = state.sheet, !state.busy.contains("sheet") else { return }
        let name = state.nameInput
        let members = state.members
        state.busy.insert("sheet")
        Task {
            defer { state.busy.remove("sheet") }
            do {
                switch sheet {
                case .addPlaceholder: try await deps.addPlaceholder(tripId, name: name, existing: members)
                case .nickname(let member), .rename(let member):
                    // TODO(api): updateMember display_name (same endpoint as the nickname)
                    try await deps.setNickname(tripId, member: member.id, nickname: name, existing: members)
                case .merge, .invite, .pending: return
                }
                state.sheet = nil
            } catch let error as AppError where error.code == .nameTaken || error.code == .validation {
                state.nameError = error.code == .nameTaken ? tr("mem_error_name_taken") : tr("mem_placeholder_name_hint")
            } catch {
                let what = if case .nickname(let member) = sheet {
                    tr("mem_err_nickname", ["name": member.displayName])
                } else if case .rename(let member) = sheet {
                    tr("mem_err_rename", ["name": member.displayName])
                } else {
                    tr("mem_err_add_placeholder", ["name": name])
                }
                effects.send(.snackbar(ErrorText.e3(what, error: error), isError: true, retry: .submitName))
            }
        }
    }

    private func approve(_ id: JoinRequestID) {
        guard let request = state.requests.first(where: { $0.id == id }) else { return }
        run(id.rawValue, what: tr("mem_err_approve", ["name": request.requesterName]), retry: .approve(id)) { [deps] in
            try await deps.approveRequest(id)
        }
    }

    private func reject(_ id: JoinRequestID) {
        guard let request = state.requests.first(where: { $0.id == id }) else { return }
        run(id.rawValue, what: tr("mem_err_reject", ["name": request.requesterName]), retry: .reject(id)) { [deps] in
            try await deps.rejectRequest(id)
        }
    }

    private func confirmDialog() {
        guard let dialog = state.dialog, let trip = state.trip else { return }
        state.dialog = nil
        switch dialog {
        case .confirmRemove(let member):
            run(member.id.rawValue, what: tr("mem_err_remove", ["name": member.displayName]), retry: .remove(member)) { [deps, tripId] in
                try await deps.removeMember(tripId, member: member.id)
            }
        case .confirmUnassign(let member):
            run(member.id.rawValue, what: tr("mem_err_unassign", ["name": member.displayName]), retry: .unassign(member)) { [deps] in
                try await deps.unassignMember(trip, member: member)
            }
        case .confirmMerge(let placeholder, let into):
            let what = tr("mem_err_merge", ["placeholder": placeholder.displayName, "member": into.displayName])
            run(placeholder.id.rawValue, what: what, retry: nil) { [deps, tripId] in
                try await deps.mergePlaceholder(tripId, placeholder: placeholder, into: into)
            }
        case .hasBalance, .unassignSettled, .approveNameTaken:
            break
        }
    }

    /// One online write guarded against double submit; maps rule errors to E4 dialogs, others to E3 snackbars.
    private func run(_ key: String, what: String, retry: MembersIntent?, _ work: @escaping @Sendable () async throws -> Void) {
        guard state.canWrite, !state.busy.contains(key) else { return }
        state.busy.insert(key)
        Task {
            defer { state.busy.remove(key) }
            do {
                try await work()
            } catch let error as AppError {
                handle(error, key: key, what: what, retry: retry)
            } catch {
                effects.send(.snackbar(ErrorText.e3(what, error: error), isError: true, retry: retry))
            }
        }
    }

    private func handle(_ error: AppError, key: String, what: String, retry: MembersIntent?) {
        let member = state.members.first { $0.id.rawValue == key }
        let request = state.requests.first { $0.id.rawValue == key }
        switch error.code {
        case .memberHasBalance:
            guard let member else { break }
            state.dialog = .hasBalance(member, amount: error.details["amount"] ?? "", owed: error.details["owed"] == "true")
            return
        case .tripLocked:
            guard let member else { break }
            state.dialog = .unassignSettled(member)
            return
        case .nameTaken:
            state.dialog = .approveNameTaken(request?.newDisplayName ?? request?.requesterName ?? "")
            return
        case .placeholderTaken:
            effects.send(.snackbar(tr("mem_info_placeholder_taken", ["name": request?.claimName ?? ""]), isError: false, retry: nil))
            return
        case .invalidTransition, .notFound:
            effects.send(.snackbar(tr("mem_info_request_gone"), isError: false, retry: nil))
            return
        default: break
        }
        effects.send(.snackbar(ErrorText.e3(what, error: error), isError: true, retry: retry))
    }
}
