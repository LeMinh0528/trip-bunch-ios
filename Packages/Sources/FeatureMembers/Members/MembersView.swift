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
        MembersScreen(state: viewModel.state, onIntent: viewModel.send, snackbar: $snackbar)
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
    /// Shown over the screen, or over the "Chờ duyệt" sheet while it is open (E3 of Duyệt / Từ chối).
    var snackbar: Binding<SnackbarMessage?> = .constant(nil)

    private var isPendingOpen: Bool { state.sheet == .pending }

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
        .background(AppColor.contentTray)
        .snackbar(isPendingOpen ? .constant(nil) : snackbar)
        .sheet(item: Binding(get: { state.sheet }, set: { if $0 == nil { onIntent(.dismissSheet) } })) { sheetContent($0) }
        // State-driven: each button (and the scrim = Huỷ) sends its intent; the ViewModel closes the dialog.
        // While the pending sheet is up its dialogs (E4) are presented from the sheet.
        .tripDialog(item: dialogBinding(inPendingSheet: false)) { dialog($0) }
    }

    private func dialogBinding(inPendingSheet: Bool) -> Binding<MembersDialog?> {
        Binding(get: { isPendingOpen == inPendingSheet ? state.dialog : nil }, set: { _ in })
    }

    private func content(_ trip: Trip) -> some View {
        ScreenBody {
            if !state.isOnline { Banner(tr("mem_offline_banner"), style: .warning) }
            // Link and QR are not always on screen: "Mời bạn bè" opens the invite sheet (wireframe 06).
            InviteFriendsButton(title: tr("mem_invite"), subtitle: tr("mem_invite_hint")) { onIntent(.openInvite) }
            if state.showsRequests { requestsSection }
            membersSection(trip)
            if state.isAlone { aloneInvite }
        }
    }

    @ViewBuilder private var requestsSection: some View {
        if state.requestsFailed {
            BlockError(title: tr("mem_err_pending_load"), message: tr("err_block_server_body")) { onIntent(.retryRequests) }
        } else if !state.requests.isEmpty {
            PendingEntryCard(requests: state.requests) { onIntent(.openPending) }
        }
    }

    private func membersSection(_ trip: Trip) -> some View {
        Group {
            SectionHeader(tr("mem_section_members", ["n": String(state.members.count)]))
            GroupedSection {
                ForEach(state.members) { member in
                    MemberRow(
                        member: member, canManage: state.isOwner && !member.isMe,
                        canUnassign: member.isClaimed && trip.status != .settled,
                        isEnabled: state.canWrite && !state.busy.contains(member.id.rawValue),
                        onNickname: { onIntent(.openNickname(member)) }, onRename: { onIntent(.openRename(member)) },
                        onRemove: { onIntent(.remove(member)) },
                        onUnassign: { onIntent(.unassign(member)) }, onMerge: { onIntent(.openMerge(member)) }
                    )
                    if member.id != state.members.last?.id { RowDivider() }
                }
                if state.isOwner && !state.isAlone {
                    RowDivider()
                    addPlaceholderRow
                }
            }
        }
    }

    /// Last row of the group (wireframe `.row.addrow`): dashed primary circle with +, primary label, whole row tappable.
    private var addPlaceholderRow: some View {
        Button { onIntent(.openAddPlaceholder) } label: {
            HStack(spacing: Spacing.sm) {
                Image(systemName: Icon.add)
                    .font(.system(size: ComponentSize.iconSmall, weight: .semibold))
                    .frame(width: 40, height: 40)  // MemberAvatar .medium
                    .overlay(Circle().strokeBorder(AppColor.primary, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])))
                    .accessibilityHidden(true)
                Text(tr("mem_add_placeholder")).typeStyle(.labelLarge)
                Spacer(minLength: 0)
            }
            .foregroundStyle(AppColor.primary)
            .frame(minHeight: TouchTarget.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!state.canWrite)
        .opacity(state.canWrite ? 1 : 0.38)
    }

    private var aloneInvite: some View {
        EmptyState(
            illustration: Illustration(.emptyMembers, scale: 0.7),
            title: tr("mem_alone_title"), message: tr("mem_alone_body")
        ) {
            GhostButton(tr("mem_add_placeholder"), icon: Icon.userAdd) { onIntent(.openAddPlaceholder) }
                .fixedSize(horizontal: true, vertical: false)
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
        case .pending:
            PendingRequestsSheet(
                requests: state.requests, busy: state.busy, canWrite: state.canWrite,
                onApprove: { onIntent(.approve($0)) }, onReject: { onIntent(.reject($0)) }, onClose: { onIntent(.dismissSheet) }
            )
            .snackbar(snackbar)
            .tripDialog(item: dialogBinding(inPendingSheet: true)) { dialog($0) }
        case .addPlaceholder, .nickname, .rename:
            MemberNameSheet(
                title: Self.nameSheetTitle(sheet),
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

    private static func nameSheetTitle(_ sheet: MembersSheet) -> String {
        switch sheet {
        case .addPlaceholder: tr("mem_add_placeholder")
        case .rename: tr("mem_rename_placeholder")
        default: tr("mem_nickname")
        }
    }

    private func dialog(_ dialog: MembersDialog) -> TripDialog {
        let cancel = TripDialog.Action(tr("action_cancel")) { onIntent(.dismissDialog) }
        let confirm = TripDialog.Action(tr("action_continue")) { onIntent(.confirmDialog) }
        let ok = TripDialog.Action(tr("action_ok")) { onIntent(.dismissDialog) }
        switch dialog {
        case .confirmRemove(let member):
            return TripDialog(
                kind: .danger, icon: Icon.userRemove, title: tr("mem_confirm_remove", ["name": member.displayName]),
                primary: .init(tr("mem_remove"), isDestructive: true) { onIntent(.confirmDialog) }, cancel: cancel
            )
        case .confirmUnassign(let member):
            return TripDialog(
                kind: .warning, icon: Icon.userRemove, title: tr("mem_unassign"),
                message: tr("mem_confirm_unassign", ["name": member.displayName]), primary: confirm, cancel: cancel
            )
        case .confirmMerge(let placeholder, let into):
            return TripDialog(
                kind: .warning, icon: Icon.users, title: tr("mem_merge"),
                message: tr("mem_confirm_merge", ["placeholder": placeholder.displayName, "member": into.displayName]),
                primary: confirm, cancel: cancel
            )
        case .hasBalance(let member, let amount, let owed):
            // E4: why the member cannot be removed, and the way out.
            return TripDialog(
                title: tr("mem_err_remove", ["name": member.displayName]),
                message: tr(owed ? "mem_error_has_balance_owed" : "mem_error_has_balance", ["name": member.displayName, "amount": amount]),
                primary: .init(tr("mem_view_balance", ["name": member.displayName])) { onIntent(.viewBalance(member.id)) },
                cancel: .init(tr("action_close")) { onIntent(.dismissDialog) },
                art: "dialog-balance", stacksActions: true
            )
        case .unassignSettled(let member):
            return TripDialog(
                kind: .warning, icon: Icon.warning, title: tr("mem_err_unassign", ["name": member.displayName]),
                message: tr("mem_err_unassign_settled"), primary: nil, cancel: ok
            )
        case .approveNameTaken(let name):
            return TripDialog(
                kind: .warning, icon: Icon.warning, title: tr("mem_err_approve", ["name": name]),
                message: tr("mem_err_approve_name_taken", ["name": name]), primary: nil, cancel: ok
            )
        }
    }
}

#Preview("Content (Owner)") { MembersScreen(state: MembersPreviewData.ownerState, onIntent: { _ in }) }
#Preview("Alone") { MembersScreen(state: MembersPreviewData.aloneState, onIntent: { _ in }) }
#Preview("Offline") { MembersScreen(state: MembersPreviewData.offlineState, onIntent: { _ in }) }
#Preview("Participant") { MembersScreen(state: MembersPreviewData.participantState, onIntent: { _ in }) }
#Preview("Loading") { MembersScreen(state: MembersUiState(), onIntent: { _ in }) }
#Preview("Error") { MembersScreen(state: MembersUiState(isLoading: false, loadError: .notFound), onIntent: { _ in }) }

#Preview("Has balance dialog") {
    MembersScreen(state: previewVariant(MembersPreviewData.ownerState) {
        $0.dialog = .hasBalance(MembersPreviewData.members[1], amount: "200.000đ", owed: false)
    }, onIntent: { _ in })
}
#Preview("Many pending") { MembersScreen(state: MembersPreviewData.manyPendingState, onIntent: { _ in }) }
#Preview("Pending sheet") {
    MembersScreen(state: previewVariant(MembersPreviewData.manyPendingState) { $0.sheet = .pending }, onIntent: { _ in })
}
#Preview("Pending sheet · approve failed (E3)") {
    MembersScreen(
        state: previewVariant(MembersPreviewData.ownerState) { $0.sheet = .pending },
        onIntent: { _ in },
        snackbar: .constant(SnackbarMessage("Chưa duyệt được Thảo. Kiểm tra mạng rồi thử lại.", style: .error,
                                            actionTitle: "Thử lại", action: {}))
    )
}
#Preview("Invite sheet") {
    MembersScreen(state: previewVariant(MembersPreviewData.ownerState) { $0.sheet = .invite }, onIntent: { _ in })
}
