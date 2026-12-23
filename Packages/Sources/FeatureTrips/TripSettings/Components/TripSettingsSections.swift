import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

struct TripInfoSection: View {
    let trip: Trip

    var body: some View {
        // One card: thumb + name + dates · destination + status, currency · timezone, then the message.
        Card {
            HStack(alignment: .top, spacing: Spacing.md) {
                TripIconBadge(icon: trip.icon, color: trip.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(trip.title).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface).lineLimit(2)
                    IconMetaLine(TripText.datesMeta(trip))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Tag(TripText.status(trip))
            }
            .accessibilityElement(children: .combine)
            Text(tr("tse_info_currency_timezone", ["currency": trip.baseCurrency.rawValue, "timezone": trip.timezone]))
                .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            if !trip.description.isEmpty {
                RowDivider()
                Text(trip.description).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)  // `.m`
            }
        }
    }
}

/// Owner only; hidden when archived (ChangeTripStatusUseCase.available).
struct TripLifecycleSection: View {
    let state: TripSettingsUiState
    let onIntent: (TripSettingsIntent) -> Void

    var body: some View {
        if !state.transitions.isEmpty {
            SectionHeader(tr("tse_section_lifecycle"))
            GroupedSection {
                ForEach(state.transitions, id: \.self) { transition in
                    if transition != state.transitions.first { RowDivider() }
                    Button { onIntent(.transitionTapped(transition)) } label: {
                        ListRow(title: title(transition), leadingIcon: icon(transition), leadingTile: true, showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .disabled(!state.canAct)
                }
            }
        }
    }

    private func title(_ transition: TripTransition) -> String {
        switch transition {
        case .start: tr("tse_start")
        case .end: tr("tse_end")
        case .reopen: tr("tse_reopen")
        }
    }

    private func icon(_ transition: TripTransition) -> String {
        switch transition {
        case .start: Icon.play
        case .end: Icon.flag
        case .reopen: Icon.retry
        }
    }
}

/// Everyone sees the trip rates; only the Owner adds / edits them (FR-TRIP-10).
struct FxRatesSection: View {
    let trip: Trip
    let state: TripSettingsUiState
    let onIntent: (TripSettingsIntent) -> Void

    var body: some View {
        SectionHeader(tr("tse_fx_rates")) {
            if state.canEditTrip {
                SmallButton(tr("tse_fx_add"), icon: Icon.add) { onIntent(.addRateTapped) }.disabled(!state.canAct)
            }
        }
        if state.rates.isEmpty {
            Text(tr("tse_fx_empty")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).padding(.horizontal, Spacing.xs)
        } else {
            GroupedSection {
                ForEach(state.rates) { rate in
                    if rate.currency != state.rates.first?.currency { RowDivider() }
                    Button { onIntent(.editRateTapped(rate.currency)) } label: { row(rate) }
                        .buttonStyle(.plain)
                        .disabled(!state.canEditTrip || !state.canAct)
                }
            }
        }
    }

    private func row(_ rate: FxRate) -> some View {
        HStack {
            Text(tr("tse_fx_unit", ["currency": rate.currency.rawValue])).typeStyle(.bodyMedium)
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(rateText(rate.rateToBase)).typeStyle(.titleSmall)
                if let reference = rate.reference {
                    Text(tr("tse_fx_reference", ["rate": rateText(reference)])).typeStyle(.bodySmall)
                        .foregroundStyle(AppColor.onSurfaceVariant)
                }
            }
        }
        .frame(minHeight: TouchTarget.row)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// "25.400 VND". ponytail: no currency-exponent formatting here (FeatureTrips does not depend on Money).
    private func rateText(_ rate: DecimalNumber) -> String {
        let number = rate.scale == 0 ? rate.mantissa.formatted() : rate.description
        return tr("common_dot_join", ["a": number, "b": trip.baseCurrency.rawValue])
    }
}

/// SCR-022 §7 "Trò chuyện nhóm": one switch, Owner only, online only (TSE-14).
struct ChatSection: View {
    let state: TripSettingsUiState
    let onIntent: (TripSettingsIntent) -> Void

    var body: some View {
        if state.showsChatSection {
            SectionHeader(tr("tse_section_chat"))
            GroupedSection {
                Toggle(isOn: Binding(get: { state.chatEnabled }, set: { onIntent(.chatToggled($0)) })) {
                    HStack(spacing: Spacing.md) {
                        IconTile(Icon.chat)
                        Text(tr("tse_chat_toggle")).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                    }
                }
                .toggleStyle(.tripSwitch)
                .frame(minHeight: TouchTarget.row)
                .disabled(!state.canToggleChat)
            }
        }
    }
}

/// Archive, transfer, leave, delete — destructive last (SCR-022 §5).
struct TripAdminSection: View {
    // Wireframe 08: the admin group sits under the rates with no subheader (8pt gap).
    let trip: Trip
    let state: TripSettingsUiState
    let onIntent: (TripSettingsIntent) -> Void

    var body: some View {
        GroupedSection {
            if state.isOwner {
                if trip.isArchived {
                    action(tr("tse_unarchive"), Icon.archive) { onIntent(.unarchiveTapped) }
                } else {
                    action(tr("tse_archive"), Icon.archive) { onIntent(.archiveTapped) }
                }
                RowDivider()
                action(tr("tse_transfer_owner"), Icon.userSettings) { onIntent(.transferTapped) }
                RowDivider()
            }
            action(tr("tse_leave"), Icon.logout) { onIntent(.leaveTapped) }
            if state.isOwner {
                RowDivider()
                action(tr("tse_delete"), Icon.delete) { onIntent(.deleteTapped) }
            }
        }
    }

    private func action(_ title: String, _ icon: String, tone: ListRow.Tone = .normal, _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) { ListRow(title: title, leadingIcon: icon, leadingTile: true, showsChevron: true, tone: tone) }
            .buttonStyle(.plain)
            .disabled(!state.canAct)
            .opacity(state.canAct ? 1 : 0.38)
    }
}
