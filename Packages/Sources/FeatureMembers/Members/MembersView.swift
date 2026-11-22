import CoreModel
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-015 entry (members tab body under the SCR-028 band).
struct MembersView: View {
    @StateObject private var viewModel: MembersViewModel
    let navigation: MembersNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> MembersViewModel, navigation: MembersNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        MembersScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .snackbar(let text, let isError, let retry):
                        snackbar = SnackbarMessage(
                            text, style: isError ? .error : .info, actionTitle: retry == nil ? nil : tr("action_retry"),
                            action: retry.map { intent in { @MainActor in viewModel.send(intent) } }
                        )
                    case .showQr(let payload): navigation.showQr(payload)
                    case .openBalance(let trip, let member): navigation.openBalance(trip, member)
                    }
                }
            }
    }
}

/// Stateless SCR-015 body.
struct MembersScreen: View {
    let state: MembersUiState
    let onIntent: (MembersIntent) -> Void

    var body: some View {
        Group {
            if state.isLoading {
                LoadingState()
            } else if let trip = state.trip {
                content(trip)
            } else {
                ErrorState(title: tr("mem_err_load_title"), message: tr("err_load_server_body")) { onIntent(.retryLoad) }
            }
        }
        .background(AppColor.background)
        .sheet(item: Binding(get: { state.sheet }, set: { if $0 == nil { onIntent(.dismissSheet) } })) { sheetContent($0) }
        .alert(
            dialogTitle, isPresented: Binding(get: { state.dialog != nil }, set: { if !$0 { onIntent(.dismissDialog) } }),
            presenting: state.dialog, actions: dialogActions, message: { Text(dialogMessage($0)) }
        )
    }

    private func content(_ trip: Trip) -> some View {
        ScreenBody {
            if !state.isOnline { Banner(tr("mem_need_network"), style: .warning) }
            JoinLinkCard(
                trip: trip, onShowQr: { onIntent(.showQr) }, onShare: { onIntent(.openInvite) },
                onCopied: { onIntent(.linkCopied) }
            )
            if state.showsRequests { requestsSection }
            membersSection(trip)
            if state.isAlone { aloneInvite }
        }
    }

    @ViewBuilder private var requestsSection: some View {
        if state.requestsFailed {
            SectionHeader(tr("mem_pending_requests"))
            BlockError(title: tr("mem_err_pending_load"), message: tr("err_block_server_body")) { onIntent(.retryRequests) }
        } else if !state.requests.isEmpty {
            SectionHeader(tr("mem_pending_requests_count", ["n": String(state.requests.count)]))
            ForEach(state.requests) { request in
                PendingRequestCard(
                    request: request, sharesPlaceholder: state.sharesPlaceholder(request),
                    isBusy: state.busy.contains(request.id.rawValue),
                    onApprove: { onIntent(.approve(request.id)) }, onReject: { onIntent(.reject(request.id)) }
                )
            }
        }
    }

    private func membersSection(_ trip: Trip) -> some View {
        Group {
            SectionHeader(tr("mem_section_members", ["n": String(state.members.count)])) {
                if state.isOwner && !state.isAlone {
                    SmallButton(tr("mem_add_placeholder"), icon: Icon.add) { onIntent(.openAddPlaceholder) }
                        .disabled(!state.canWrite)
                }
            }
            GroupedSection {
                ForEach(state.members) { member in
                    MemberRow(
                        member: member, canManage: state.isOwner && !member.isMe,
                        canUnassign: member.isClaimed && trip.status != .settled,
                        isEnabled: state.canWrite && !state.busy.contains(member.id.rawValue),
                        onNickname: { onIntent(.openNickname(member)) }, onRemove: { onIntent(.remove(member)) },
                        onUnassign: { onIntent(.unassign(member)) }, onMerge: { onIntent(.openMerge(member)) }
                    )
                    if member.id != state.members.last?.id { RowDivider() }
                }
            }
        }
    }

    private var aloneInvite: some View {
        EmptyState(
            illustration: Illustration(Icon.users, satellites: [Icon.link, Icon.qr]),
            title: tr("mem_alone_title"), message: tr("mem_alone_body")
        ) {
            SmallButton(tr("mem_add_placeholder"), icon: Icon.userAdd) { onIntent(.openAddPlaceholder) }
                .disabled(!state.canWrite)
            if !state.isOnline { OfflineNote(tr("mem_need_network")) }
        }
    }

    // MARK: Sheets and dialogs

    @ViewBuilder private func sheetContent(_ sheet: MembersSheet) -> some View {
        switch sheet {
        case .invite:
            InviteSheet(
                tripTitle: state.trip?.title ?? "", joinURL: state.trip?.joinURL, isArchived: state.trip?.isArchived == true,
                onShowQr: { onIntent(.showQr) }, onCopied: { onIntent(.linkCopied) }
            )
            .shortSheet()
        case .addPlaceholder, .nickname:
            MemberNameSheet(
                title: sheet == .addPlaceholder ? tr("mem_add_placeholder") : tr("mem_nickname"),
                actionTitle: sheet == .addPlaceholder ? tr("mem_add_placeholder") : tr("action_save"),
                name: state.nameInput, error: state.nameError, isBusy: state.busy.contains("sheet"),
                onNameChange: { onIntent(.nameChanged($0)) }, onSubmit: { onIntent(.submitName) }
            )
        case .merge(let placeholder):
            MergeTargetSheet(
                placeholder: placeholder, candidates: state.members.filter { !$0.isPlaceholder },
                onPick: { onIntent(.mergeInto($0)) }, onClose: { onIntent(.dismissSheet) }
            )
        }
    }

    private var dialogTitle: String {
        switch state.dialog {
        case .confirmRemove(let member): tr("mem_confirm_remove", ["name": member.displayName])
        case .confirmUnassign: tr("mem_unassign")
        case .confirmMerge: tr("mem_merge")
        case .hasBalance(let member, _, _): tr("mem_err_remove", ["name": member.displayName])
        case .unassignSettled(let member): tr("mem_err_unassign", ["name": member.displayName])
        case .approveNameTaken(let name): tr("mem_err_approve", ["name": name])
        case nil: ""
        }
    }

    private func dialogMessage(_ dialog: MembersDialog) -> String {
        switch dialog {
        case .confirmRemove: ""
        case .confirmUnassign(let member): tr("mem_confirm_unassign", ["name": member.displayName])
        case .confirmMerge(let placeholder, let into):
            tr("mem_confirm_merge", ["placeholder": placeholder.displayName, "member": into.displayName])
        case .hasBalance(let member, let amount, let owed):
            tr(owed ? "mem_error_has_balance_owed" : "mem_error_has_balance", ["name": member.displayName, "amount": amount])
        case .unassignSettled: tr("mem_err_unassign_settled")
        case .approveNameTaken(let name): tr("mem_err_approve_name_taken", ["name": name])
        }
    }

    @ViewBuilder private func dialogActions(_ dialog: MembersDialog) -> some View {
        switch dialog {
        case .confirmRemove:
            Button(tr("mem_remove"), role: .destructive) { onIntent(.confirmDialog) }
            Button(tr("action_cancel"), role: .cancel) { onIntent(.dismissDialog) }
        case .confirmUnassign, .confirmMerge:
            Button(tr("action_continue")) { onIntent(.confirmDialog) }
            Button(tr("action_cancel"), role: .cancel) { onIntent(.dismissDialog) }
        case .hasBalance(let member, _, _):
            Button(tr("mem_view_balance", ["name": member.displayName])) { onIntent(.viewBalance(member.id)) }
            Button(tr("action_close"), role: .cancel) { onIntent(.dismissDialog) }
        case .unassignSettled, .approveNameTaken:
            Button(tr("action_ok"), role: .cancel) { onIntent(.dismissDialog) }
        }
    }
}

#Preview("Content (Owner)") { MembersScreen(state: MembersPreviewData.ownerState, onIntent: { _ in }) }
#Preview("Alone") { MembersScreen(state: MembersPreviewData.aloneState, onIntent: { _ in }) }
#Preview("Offline") { MembersScreen(state: MembersPreviewData.offlineState, onIntent: { _ in }) }
#Preview("Participant") { MembersScreen(state: MembersPreviewData.participantState, onIntent: { _ in }) }
#Preview("Loading") { MembersScreen(state: MembersUiState(), onIntent: { _ in }) }
#Preview("Error") { MembersScreen(state: MembersUiState(isLoading: false, loadError: .notFound), onIntent: { _ in }) }
