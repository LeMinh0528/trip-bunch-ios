import CoreModel
import DesignSystem
import PrepDomain
import SwiftUI
import TripDomain

/// "Thêm mục" / "Sửa mục" (SCR-036 §1.1): name (focused), kind, assignee, due date (tasks), note.
struct PrepEditorSheet: View {
    let editor: PrepEditor
    let state: PrepUiState
    let onIntent: (PrepIntent) -> Void
    @FocusState private var isNameFocused: Bool
    @State private var isPickingDate = false

    private var draft: PrepDraft { editor.draft }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            SheetTitle(tr(editor.isNew ? "prp_add_title" : "prp_edit_title"))
            nameField
            SegmentedControl(
                options: [tr("prp_sec_tasks"), tr("prp_sec_items")],
                selection: Binding(get: { draft.kind == .task ? 0 : 1 }, set: { onIntent(.setKind($0 == 0 ? .task : .item)) }),
                isSmall: true
            )
            if showsAssignee { assigneeRow }
            HStack(spacing: Spacing.sm) {
                if draft.kind == .task {
                    Chip(draft.dueDate.map { PrepText.due($0, overdue: false) } ?? tr("prp_add_due"), leadingIcon: PrepIcon.due) {
                        isPickingDate = true
                    }
                }
                if !editor.isNoteOpen { Chip(tr("prp_field_note"), leadingIcon: Icon.add) { onIntent(.openNote) } }
            }
            if editor.isNoteOpen {
                TextAreaField(
                    tr("prp_field_note"), placeholder: "",
                    text: Binding(get: { draft.note }, set: { onIntent(.setNote($0)) }), maxLength: PrepRules.noteMax
                )
            }
            buttons
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.lg)
        .padding(.bottom, Spacing.sm)
        .onAppear { if editor.isNew { isNameFocused = true } }
        .sheet(isPresented: $isPickingDate) { datePicker }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(tr("prp_field_name")).typeStyle(.bodySmall).foregroundStyle(isNameFocused ? AppColor.primary : AppColor.onSurfaceVariant)
            TextField(tr("prp_field_name_hint"), text: Binding(get: { draft.title }, set: { onIntent(.setTitle($0)) }))
                .typeStyle(.bodyLarge)
                .foregroundStyle(AppColor.onSurface)
                .tint(AppColor.primary)
                .focused($isNameFocused)
                .submitLabel(editor.isNew ? .next : .done)
                .onSubmit { onIntent(editor.isNew ? .editorAdd : .editorSave) }
                .accessibilityLabel(tr("prp_field_name"))
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .frame(minHeight: 56, alignment: .leading)
        .overlay {
            RoundedRectangle(cornerRadius: Radius.lg)
                .strokeBorder(isNameFocused ? AppColor.primary : AppColor.outline, lineWidth: isNameFocused ? 2 : 1)
        }
        .contentShape(Rectangle())
        .onTapGesture { isNameFocused = true }
    }

    /// A member may only set nobody / themself, so the row is hidden while someone else holds the item.
    private var showsAssignee: Bool {
        state.isOwner || editor.originalAssignee == nil || editor.originalAssignee == state.me
    }

    private var assigneeRow: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(tr("prp_field_assignee")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.sm) {
                    Chip(tr("prp_assignee_none"), isSelected: draft.assigneeId == nil) { onIntent(.setAssignee(nil)) }
                    if let me = state.me {
                        Chip(tr("prp_assignee_me"), isSelected: draft.assigneeId == me) { onIntent(.setAssignee(me)) }
                    }
                    ForEach(state.otherMembers) { member in
                        Chip(member.displayName, isSelected: draft.assigneeId == member.id) { onIntent(.setAssignee(member.id)) }
                    }
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        HStack(spacing: Spacing.sm) {
            if !editor.isNew, editor.canDelete {
                Button(tr("prp_delete")) { onIntent(.editorDelete) }
                    .typeStyle(.labelLarge)
                    .foregroundStyle(AppColor.error)
                    .frame(minHeight: TouchTarget.minimum)
            }
            Spacer(minLength: 0)
            if editor.isNew {
                SecondaryButton(tr("prp_done")) { onIntent(.editorDone) }.fixedSize()
                PrimaryButton(tr("prp_add")) { onIntent(.editorAdd) }.fixedSize()
                    .disabled(editor.trimmedTitle.isEmpty)
            } else {
                PrimaryButton(tr("prp_save")) { onIntent(.editorSave) }.fixedSize()
                    .disabled(editor.trimmedTitle.isEmpty)
            }
        }
    }

    private var datePicker: some View {
        VStack(spacing: Spacing.md) {
            DatePicker(
                tr("prp_add_due"),
                selection: Binding(
                    get: { (draft.dueDate ?? state.suggestedDue).startOfDay(in: utc) },
                    set: { onIntent(.setDue(LocalDate($0, in: utc))) }
                ),
                displayedComponents: [.date]
            )
            .datePickerStyle(.graphical)
            .environment(\.timeZone, utc)
            .tint(AppColor.primary)
            HStack {
                if draft.dueDate != nil {
                    TextButton(tr("trf_date_sheet_clear")) {
                        onIntent(.setDue(nil))
                        isPickingDate = false
                    }
                }
                Spacer()
                PrimaryButton(tr("prp_done")) {
                    if draft.dueDate == nil { onIntent(.setDue(state.suggestedDue)) }
                    isPickingDate = false
                }
                .fixedSize()
            }
        }
        .padding(Spacing.lg)
        .shortSheet()
    }

    private var utc: TimeZone { TimeZone(identifier: "UTC") ?? .current }
}
