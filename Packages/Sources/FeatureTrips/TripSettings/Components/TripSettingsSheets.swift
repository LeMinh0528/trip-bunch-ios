import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// Add / edit one trip fx rate (Owner). Adding first asks for the currency.
struct FxRateSheet: View {
    let currency: CurrencyCode?
    let base: CurrencyCode
    let initialText: String
    let error: String?
    let isSubmitting: Bool
    let isOnline: Bool
    let onSave: (CurrencyCode, String) -> Void
    let onClose: () -> Void

    @State private var picked: CurrencyCode?
    @State private var text = ""
    @State private var isPickerVisible = false

    private var selected: CurrencyCode? { currency ?? picked }

    var body: some View {
        SheetScaffold(tr("tse_fx_rates"), subtitle: selected.map { tr("tse_fx_edit_title", ["currency": $0.rawValue, "base": base.rawValue]) },
                      onClose: onClose) {
            if currency == nil {
                SelectField(tr("tse_fx_currency"), value: picked?.rawValue ?? tr("trf_date_none")) { isPickerVisible = true }
            }
            if let selected {
                FormField(
                    tr("tse_fx_rate_label", ["currency": selected.rawValue, "base": base.rawValue]),
                    placeholder: "0", text: $text, error: error, keyboard: .decimalPad
                )
            }
        } footer: {
            StickyFooter {
                if !isOnline { OfflineNote(tr("tse_need_network")) }
                PrimaryButton(tr("action_save"), isLoading: isSubmitting) {
                    if let selected { onSave(selected, text) }
                }
                .disabled(selected == nil || text.isEmpty || !isOnline)
            }
        }
        .onAppear { text = initialText }
        .sheet(isPresented: $isPickerVisible) {
            CurrencyPickerSheet(
                title: tr("tse_fx_add"), selected: picked ?? base,
                onSelect: {
                    picked = $0
                    isPickerVisible = false
                },
                onClose: { isPickerVisible = false }
            )
            .fullHeightSheet()
        }
    }
}

/// Pick the member who becomes Owner (real, active members only).
struct TransferOwnerSheet: View {
    let candidates: [TripMember]
    let onPick: (TripMember) -> Void
    let onClose: () -> Void

    var body: some View {
        SheetScaffold(tr("tse_transfer_owner"), subtitle: tr("tse_transfer_pick"), onClose: onClose) {
            if candidates.isEmpty {
                Text(tr("tse_transfer_empty")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            } else {
                GroupedSection(isFlat: true) {
                    ForEach(candidates) { member in
                        if member.id != candidates.first?.id { RowDivider() }
                        Button { onPick(member) } label: {
                            HStack(spacing: Spacing.md) {
                                MemberAvatar(name: member.displayName, seed: member.id.rawValue)
                                Text(member.displayName).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                                Spacer()
                                Tag(member.role.label)
                            }
                            .frame(minHeight: TouchTarget.row)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

/// Permanent delete: type the exact title (SCR-022).
struct DeleteTripSheet: View {
    let state: TripSettingsUiState
    let onIntent: (TripSettingsIntent) -> Void

    var body: some View {
        SheetScaffold(tr("tse_delete"), onClose: { onIntent(.dismissSheet) }) {
            Banner(tr("tse_delete_warning", ["trip": state.trip?.title ?? ""]), style: .danger)
            FormField(
                tr("tse_delete_type_title"), placeholder: state.trip?.title ?? "",
                text: Binding(get: { state.deleteText }, set: { onIntent(.deleteTextChanged($0)) })
            )
        } footer: {
            StickyFooter {
                if !state.isOnline { OfflineNote(tr("tse_need_network")) }
                PrimaryButton(tr("tse_delete"), icon: Icon.delete, isLoading: state.isSubmitting, isDestructive: true) { onIntent(.confirmDelete) }
                    .disabled(!state.deleteMatches || !state.canAct)
            }
        }
    }
}

#Preview("Fx rate") {
    FxRateSheet(currency: .usd, base: .vnd, initialText: "25400", error: nil, isSubmitting: false, isOnline: true,
                onSave: { _, _ in }, onClose: {})
}

#Preview("Transfer owner") {
    TransferOwnerSheet(candidates: PreviewSamples.members.filter { !$0.isMe && !$0.isPlaceholder }, onPick: { _ in }, onClose: {})
}

#Preview("Delete") {
    DeleteTripSheet(state: TripSettingsPreviewData.owner, onIntent: { _ in })
}
