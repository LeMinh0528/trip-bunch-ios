import CoreModel
import CoreModelUI
import DesignSystem
import PrepDomain
import SwiftUI
import TripDomain

/// SCR-036 entry: the "Chuẩn bị" tab body under the SCR-028 band.
struct PrepView: View {
    @StateObject private var viewModel: PrepViewModel
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> PrepViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel())
    }

    var body: some View {
        PrepScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .message(let text, let isError): snackbar = SnackbarMessage(text, style: isError ? .error : .info)
                    }
                }
            }
    }
}

/// Stateless SCR-036 body (wireframe 16).
struct PrepScreen: View {
    let state: PrepUiState
    let onIntent: (PrepIntent) -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if state.isLoading {
                LoadingState().frame(maxHeight: .infinity, alignment: .top).contentTray()
            } else {
                content
                if state.showsFab {
                    ExtendedFab(tr("prp_add")) { onIntent(.add) }
                        .padding(.trailing, Spacing.lg)
                        .padding(.bottom, Spacing.lg)
                }
            }
        }
        .sheet(item: Binding(get: { state.editor }, set: { if $0 == nil { onIntent(.closeEditor) } })) { editor in
            PrepEditorSheet(editor: editor, state: state, onIntent: onIntent).shortSheet()
        }
        .sheet(isPresented: Binding(get: { state.suggest != nil }, set: { if !$0 { onIntent(.closeSuggest) } })) {
            PrepSuggestSheet(state: state, onIntent: onIntent).fullHeightSheet()
        }
        .tripDialog(isPresented: Binding(get: { state.isClearConfirmShown }, set: { _ in })) {
            TripDialog(
                kind: .danger, icon: Icon.delete, title: tr("prp_clear_done_title", ["n": String(state.done.count)]),
                primary: .init(tr("prp_clear_done_confirm"), isDestructive: true) { onIntent(.confirmClear) },
                cancel: .init(tr("action_cancel")) { onIntent(.cancelClear) }
            )
        }
        .confirmationDialog(
            tr("prp_unclaim"),
            isPresented: Binding(get: { state.unclaimTarget != nil }, set: { if !$0 { onIntent(.cancelUnclaim) } }),
            titleVisibility: .hidden
        ) {
            Button(tr("prp_unclaim"), role: .destructive) { onIntent(.confirmUnclaim) }
            Button(tr("action_cancel"), role: .cancel) { onIntent(.cancelUnclaim) }
        }
    }

    private var content: some View {
        ScreenBody(clearsFab: state.showsFab, fillsViewport: state.items.isEmpty) {
            if state.items.isEmpty {
                empty
            } else {
                PrepProgressCard(state: state, onIntent: onIntent)
                section(tr("prp_sec_tasks"), state.tasks)
                section(tr("prp_sec_items"), state.shared)
                doneSection
            }
        }
    }

    /// Owner: Dùng gợi ý + Tự thêm; member: Thêm mục. Archived: no action.
    private var empty: some View {
        // ponytail: no dedicated prep illustration yet (SRS open question 2); the itinerary scene stands in.
        EmptyState(illustration: Illustration(.emptyItinerary), title: tr("prp_empty_title"), message: tr("prp_empty_body")) {
            if state.canSuggest {
                PrimaryButton(tr("prp_empty_suggest"), icon: PrepIcon.suggest) { onIntent(.openSuggest) }
                TextButton(tr("prp_empty_manual")) { onIntent(.add) }
            } else if !state.isReadOnly {
                PrimaryButton(tr("prp_add_title"), icon: Icon.add) { onIntent(.add) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private func section(_ title: String, _ items: [PrepItem]) -> some View {
        if !items.isEmpty {
            SectionHeader(title)
            rows(items)
        }
    }

    private func rows(_ items: [PrepItem]) -> some View {
        GroupedSection {
            ForEach(items) { item in
                PrepItemRow(item: item, state: state, onIntent: onIntent)
                if item.id != items.last?.id { RowDivider() }
            }
        }
    }

    @ViewBuilder private var doneSection: some View {
        let done = state.done
        if !done.isEmpty {
            HStack(spacing: Spacing.xs) {
                Button { onIntent(.toggleDoneSection) } label: {
                    HStack(spacing: Spacing.xs) {
                        Text(tr("prp_sec_done", ["n": String(done.count)])).sectionTitleStyle()
                        Spacer(minLength: 0)
                        Image(systemName: state.isDoneExpanded ? Icon.chevronUp : Icon.chevronDown)
                            .foregroundStyle(AppColor.onSurfaceVariant)
                    }
                    .frame(minHeight: TouchTarget.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isHeader)
                if state.isOwner, !state.isReadOnly {
                    TextButton(tr("prp_clear_done")) { onIntent(.clearDone) }
                }
            }
            .padding(.horizontal, Spacing.xs)
            if state.isDoneExpanded { rows(done) }
        }
    }
}

/// "{done}/{total} xong", meter and the §1.2 hint; Gợi ý for the Owner. All done: green tick, one line.
struct PrepProgressCard: View {
    let state: PrepUiState
    let onIntent: (PrepIntent) -> Void

    var body: some View {
        let done = state.done.count
        let total = state.items.count
        let allDone = done == total
        Card {
            HStack(spacing: Spacing.md) {
                IconTile(allDone ? Icon.checkCircle : PrepIcon.checklist, tint: allDone ? AppColor.success : AppColor.onSecondaryContainer)
                Text(allDone ? tr("prp_all_done") : tr("prp_progress", ["done": String(done), "total": String(total)]))
                    .typeStyle(.titleSmall)
                    .foregroundStyle(AppColor.onSurface)
                Spacer(minLength: 0)
                if state.canSuggest {
                    TextButton(tr("prp_suggest"), icon: PrepIcon.suggest) { onIntent(.openSuggest) }
                        .padding(.vertical, -Spacing.sm)
                }
            }
            if !allDone {
                Meter(numerator: Int64(done), denominator: Int64(total))
                    .accessibilityHidden(false)
                    .accessibilityLabel(tr("prp_progress", ["done": String(done), "total": String(total)]))
                if let hint = state.hint {
                    hintText(hint)
                }
            }
        }
    }

    @ViewBuilder private func hintText(_ hint: PrepHint) -> some View {
        switch hint {
        case .overdue(let title):
            Text(tr("prp_hint_overdue", ["title": title])).typeStyle(.bodyMedium).foregroundStyle(AppColor.error)
        case .unclaimed(let n): line(tr("prp_hint_unclaimed", ["n": String(n)]))
        case .mine(let n): line(tr("prp_hint_mine", ["n": String(n)]))
        case .dueSoon(let title, let date): line(tr("prp_hint_due_soon", ["title": title, "date": PrepText.date(date)]))
        case .left(let n): line(tr("prp_hint_left", ["n": String(n)]))
        }
    }

    private func line(_ text: String) -> some View {
        Text(text).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant)
    }
}
