import DesignSystem
import SwiftUI
import UserDomain

/// "Tài khoản & dữ liệu": export states, logout (registered) or "Xoá dữ liệu" (guest), delete account.
struct AccountSection: View {
    let state: SettingsUiState
    let onIntent: (SettingsIntent) -> Void

    private var canWrite: Bool { state.isOnline && state.busy == nil }

    var body: some View {
        SectionHeader(tr("prf_section_account"))
        GroupedSection {
            exportRows
            RowDivider()
            if state.isGuest {
                row(tr("prf_delete_guest_data"), icon: Icon.delete, tone: .danger) { onIntent(.guestDeleteTapped) }
            } else {
                row(tr("prf_logout"), icon: Icon.logout) { onIntent(.logoutTapped) }
                RowDivider()
                row(tr("prf_delete_account"), icon: Icon.delete, tone: .danger) { onIntent(.deleteAccountTapped) }
            }
        }
        if !state.isOnline {
            OfflineNote(tr("prf_export_need_network"))
            OfflineNote(tr(state.isGuest ? "prf_delete_guest_need_network" : "prf_logout_need_network"))
        }
    }

    @ViewBuilder private var exportRows: some View {
        switch state.export.status {
        case .processing:
            ListRow(title: tr("prf_export_data"), subtitle: tr("prf_export_processing"), leadingIcon: Icon.download)
        case .ready:
            row(tr("prf_export_data"), icon: Icon.download) { onIntent(.exportTapped) }
            RowDivider()
            Button { onIntent(.downloadTapped) } label: {
                ListRow(title: tr("prf_export_download"), leadingIcon: Icon.download, showsChevron: true)
            }
            .buttonStyle(.plain)
            .disabled(!state.isOnline)
        case .failed, .expired:
            row(tr("prf_export_again"), subtitle: tr(state.export.status == .failed ? "prf_export_failed" : "prf_export_expired"),
                icon: Icon.download) { onIntent(.exportTapped) }
        case .none:
            row(tr("prf_export_data"), icon: Icon.download) { onIntent(.exportTapped) }
        }
    }

    private func row(
        _ title: String, subtitle: String? = nil, icon: String, tone: ListRow.Tone = .normal, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ListRow(title: title, subtitle: subtitle, leadingIcon: icon, showsChevron: true, tone: tone)
        }
        .buttonStyle(.plain)
        .disabled(!canWrite)
    }
}
