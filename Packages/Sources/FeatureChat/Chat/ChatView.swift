import ChatDomain
import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-019 entry, shown full screen over SCR-028 (TRD-07).
struct ChatView: View {
    @StateObject private var viewModel: ChatViewModel
    let navigation: ChatNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> ChatViewModel, navigation: ChatNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        ChatScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .close: navigation.close()
                    case .openMembers: navigation.openMembers()
                    case .openSyncStatus: navigation.openSyncStatus()
                    case .closedRemotely: navigation.closedRemotely()
                    case .error(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
    }
}

/// Stateless SCR-019: header, offline note, messages (or skeleton / E7 / empty), composer.
struct ChatScreen: View {
    let state: ChatUiState
    let onIntent: (ChatIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ChatHeader(state: state, onIntent: onIntent)
            VStack(spacing: 0) {
                if !state.isOnline, !state.messages.isEmpty {
                    OfflineNote(tr("cht_offline")).padding(.horizontal, Spacing.lg).padding(.vertical, Spacing.sm)
                }
                content.frame(maxWidth: .infinity, maxHeight: .infinity)
                ChatComposer(state: state, onIntent: onIntent)
            }
            .contentTray()
        }
        .background(AppColor.headerBand.ignoresSafeArea())
    }

    @ViewBuilder private var content: some View {
        if state.showsSkeleton {
            ChatSkeleton()
        } else if state.showsError, let code = state.loadError {
            ErrorState(
                title: tr("cht_err_load_title"), message: ErrorText.loadBody(AppError(code)), retryTitle: tr("cht_retry"),
                illustration: .chatError  // chat's own picture (bubble + retry + alert) for server and network alike
            ) { onIntent(.retry) }
        } else if state.messages.isEmpty {
            EmptyState(illustration: Illustration(.emptyChat), title: tr("cht_empty"), message: tr("cht_empty_body"))
        } else {
            ChatMessageList(state: state, onIntent: onIntent)
        }
    }
}

private struct ChatHeader: View {
    let state: ChatUiState
    let onIntent: (ChatIntent) -> Void

    var body: some View {
        HStack(spacing: Spacing.xs) {
            TopBarIconButton(Icon.chevronDown, accessibilityLabel: tr("cht_close")) { onIntent(.close) }
            Button { onIntent(.openMembers) } label: {
                HStack(spacing: Spacing.sm) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(tr("cht_title")).typeStyle(.titleLarge).foregroundStyle(AppColor.onSurface).lineLimit(1)
                        Text(state.isOnline ? memberCountText : tr("common_offline"))
                            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    AvatarStack(
                        state.roomMembers.map { ($0.displayName, $0.id.rawValue) }, limit: 3, ring: AppColor.headerBand,
                        total: state.memberCount
                    )
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tr("common_dot_join", ["a": tr("cht_title"), "b": memberCountText]))
            .accessibilityAddTraits(.isButton)
        }
        .padding(.leading, Spacing.xs)
        .padding(.trailing, Spacing.lg)
        .frame(minHeight: ComponentSize.topAppBar)
    }

    private var memberCountText: String { tr("cht_member_count", ["n": String(state.memberCount)]) }
}

/// Oldest at the top; opens at the newest and follows new ones. Reaching the top loads 50 older messages (CHT-03).
private struct ChatMessageList: View {
    let state: ChatUiState
    let onIntent: (ChatIntent) -> Void
    /// First row before an older page arrives: kept in place once the page is prepended.
    @State private var anchor: ChatMessageID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.sm) {
                    olderRow
                    ForEach(state.messages) { message in
                        ChatMessageRow(
                            message: message, isMine: state.isMine(message), sender: state.sender(message),
                            hasMembers: !state.members.isEmpty, timeZone: state.trip?.timeZone ?? .current,
                            onRejectedTap: { onIntent(.openRejected) }
                        )
                        .id(message.id)
                    }
                }
                .padding(Spacing.lg)
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear { if let last = state.messages.last?.id { proxy.scrollTo(last, anchor: .bottom) } }
            .onChange(of: state.messages.last?.id) { last in
                // New message at the end (mine or realtime); Reduce Motion: no animated scroll.
                guard let last else { return }
                announceIfIncoming()
                if reduceMotion { proxy.scrollTo(last, anchor: .bottom) } else { withAnimation { proxy.scrollTo(last, anchor: .bottom) } }
            }
            .onChange(of: state.messages.first?.id) { _ in
                if let anchor { proxy.scrollTo(anchor, anchor: .top) }
                anchor = nil
            }
        }
    }

    /// VoiceOver reads a new message from someone else without cutting off what it is saying (polite).
    private func announceIfIncoming() {
        guard UIAccessibility.isVoiceOverRunning, let message = state.messages.last, !state.isMine(message) else { return }
        let name = state.sender(message)?.displayName ?? tr("cht_deleted_user")
        let text = NSAttributedString(
            string: tr("common_dot_join", ["a": name, "b": message.body]), attributes: [.accessibilitySpeechQueueAnnouncement: true]
        )
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    @ViewBuilder private var olderRow: some View {
        if state.loadOlderFailed {
            HStack(spacing: Spacing.sm) {
                Text(tr("cht_err_load_more")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                SmallButton(tr("cht_retry")) { onIntent(.loadOlder) }
            }
            .frame(maxWidth: .infinity)
        } else if state.olderCursor != nil {
            ProgressView()
                .frame(maxWidth: .infinity)
                .accessibilityLabel(tr("cht_loading_older"))
                .onAppear {
                    guard state.canLoadOlder else { return }
                    anchor = state.messages.first?.id
                    onIntent(.loadOlder)
                }
        }
    }
}

private struct ChatMessageRow: View {
    let message: ChatMessage
    let isMine: Bool
    let sender: TripMember?
    let hasMembers: Bool
    let timeZone: TimeZone
    let onRejectedTap: () -> Void

    var body: some View {
        if isMine {
            VStack(alignment: .trailing, spacing: Spacing.xs) {
                bubble(mine: true)
                status
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, Spacing.xl * 2)
        } else {
            HStack(alignment: .bottom, spacing: Spacing.sm) {
                MemberAvatar(name: senderName, seed: message.senderMemberId.rawValue, size: .small)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("common_dot_join", ["a": senderName, "b": DateText.time(message.createdAt, timeZone: timeZone)]))
                        .typeStyle(.labelSmall).foregroundStyle(AppColor.onSurfaceVariant)
                    bubble(mine: false)
                }
            }
            .padding(.trailing, Spacing.xl * 2)
            .accessibilityElement(children: .combine)
        }
    }

    /// Member gone from the local list: the account was deleted (BR-CHAT-03). Empty until the members arrive.
    private var senderName: String { sender?.displayName ?? (hasMembers ? tr("cht_deleted_user") : "") }

    private func bubble(mine: Bool) -> some View {
        Text(message.body)
            .typeStyle(.bodyMedium)
            .foregroundStyle(mine ? AppColor.onPrimary : AppColor.onSurface)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(mine ? AppColor.primary : AppColor.surfaceContainerHigh, in: RoundedRectangle(cornerRadius: Radius.lg))
            .textSelection(.enabled)
    }

    @ViewBuilder private var status: some View {
        switch message.syncStatus {
        case .pending:
            Text(tr("cht_sending")).typeStyle(.labelSmall).foregroundStyle(AppColor.onSurfaceVariant)
        case .rejected:
            Button(action: onRejectedTap) {
                Label(tr("common_dot_join", ["a": tr("cht_rejected"), "b": tr("cht_rejected_view")]), systemImage: Icon.alert)
                    .typeStyle(.labelSmall).foregroundStyle(AppColor.error)
            }
            .buttonStyle(.plain)
            .frame(minHeight: TouchTarget.minimum)
        case .synced:
            EmptyView()
        }
    }
}

/// Text field (≤ 2,000 code points) + send, disabled while the trimmed text is empty.
private struct ChatComposer: View {
    let state: ChatUiState
    let onIntent: (ChatIntent) -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: Spacing.sm) {
            TextField(tr("cht_composer_placeholder"), text: Binding(get: { state.draft }, set: { onIntent(.draftChanged($0)) }), axis: .vertical)
                .typeStyle(.bodyMedium)
                .lineLimit(1...5)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
                .background(AppColor.surfaceContainerHigh, in: RoundedRectangle(cornerRadius: 22))
            Button { onIntent(.send) } label: {
                Image(systemName: Icon.send)
                    .font(.system(size: ComponentSize.iconSmall))
                    .foregroundStyle(state.canSend ? AppColor.onPrimary : AppColor.disabledContent)
                    .frame(width: TouchTarget.minimum, height: TouchTarget.minimum)
                    .background(state.canSend ? AppColor.primary : AppColor.disabledContainer, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(!state.canSend)
            .accessibilityLabel(tr("cht_send"))
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .overlay(alignment: .top) { RowDivider() }
    }
}

/// "SCR-019 · Đang tải": bubble placeholders while nothing is cached.
private struct ChatSkeleton: View {
    var body: some View {
        VStack(spacing: Spacing.md) {
            Spacer()
            ForEach(0..<2, id: \.self) { _ in
                HStack(alignment: .bottom, spacing: Spacing.sm) {
                    Circle().fill(AppColor.surfaceContainerHighest).frame(width: 24, height: 24)
                    VStack(alignment: .leading, spacing: 6) {
                        SkeletonBar(width: 80)
                        RoundedRectangle(cornerRadius: Radius.lg).fill(AppColor.surfaceContainerHighest).frame(width: 200, height: 36)
                    }
                    Spacer()
                }
                HStack {
                    Spacer()
                    RoundedRectangle(cornerRadius: Radius.lg).fill(AppColor.surfaceContainerHighest).frame(width: 180, height: 36)
                }
            }
        }
        .padding(Spacing.lg)
        .accessibilityElement()
        .accessibilityLabel(tr("common_loading"))
    }
}

#Preview("Conversation") { ChatScreen(state: ChatPreviewData.conversation, onIntent: { _ in }) }
#Preview("Empty") { ChatScreen(state: ChatPreviewData.empty, onIntent: { _ in }) }
#Preview("Rejected") { ChatScreen(state: ChatPreviewData.rejected, onIntent: { _ in }) }
#Preview("Loading") { ChatScreen(state: ChatUiState(tripId: ChatPreviewData.tripId), onIntent: { _ in }) }
#Preview("Load error") { ChatScreen(state: ChatPreviewData.loadError, onIntent: { _ in }) }
#Preview("Offline") { ChatScreen(state: ChatPreviewData.offline, onIntent: { _ in }) }
